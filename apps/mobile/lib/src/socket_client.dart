import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'wire.dart';

/// [mustUpdate]: the server no longer speaks this version's protocol. Nothing
/// connects again until the app is updated.
enum SocketStatus { disconnected, connecting, connected, mustUpdate }

/// The single persistent socket.
///
/// Written around the assumption that the connection drops constantly — which
/// on Tajik mobile data outside Dushanbe it does. Reconnect is automatic with
/// exponential backoff and jitter (jitter matters: without it, every client in
/// a cell that just came back reconnects in the same instant and knocks the
/// gateway over again).
///
/// It keeps no messages. What was composed offline waits in the local database,
/// and `ChatRepository` sends it from there.
class SocketClient {
  SocketClient({
    required this.wsUrl,
    WireOpener? open,
    String Function()? locale,
    Random? chance,
    this.onBytes,
  })  : _openWire = open ?? openWebSocket,
        _locale = locale,
        _chance = chance ?? Random();

  final String wsUrl;

  /// Told how many bytes each frame has, those sent and those heard.
  final void Function(int count)? onBytes;
  final WireOpener _openWire;
  final String Function()? _locale;
  final Random _chance;

  static const protocolVersion = 1;

  /// From the first knock to `ready`. Past it the attempt is given up.
  static const patience = Duration(seconds: 20);
  static const pingEvery = Duration(seconds: 25);

  /// How long a connection that may have died in the background has to answer.
  static const proofWithin = Duration(seconds: 5);

  Wire? _wire;
  StreamSubscription<String>? _subscription;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  /// Runs while something has to come from the server soon.
  Timer? _answerTimer;

  String? _token;
  String? _deviceId;

  /// This phone's own id, by which the server knows it.
  String? get deviceId => _deviceId;
  int _attempt = 0;
  bool _closed = false;

  /// Counts the connections made. Whatever still arrives from an earlier one is
  /// put aside.
  int _turn = 0;
  DateTime? _openedAt;

  /// Whether anything came since the last ping.
  bool _heard = false;

  /// True once the gateway has refused our token and before a new one arrives.
  ///
  /// Reconnecting is suspended while it is set. The backoff would otherwise
  /// keep presenting the same rejected token every few seconds forever — a
  /// slower way to fail, and one that burns the radio on a metered connection
  /// doing it.
  bool _awaitingToken = false;

  /// Refusals since the last `ready`. The first is answered with a new token at
  /// once, the next ones wait like any other failure.
  int _refusals = 0;

  /// Called when the gateway rejects the token, so the owner can rotate it and
  /// hand a new one back through [updateToken]. When it ends without one, the
  /// same token is tried again after the usual wait.
  Future<void> Function()? onUnauthorized;

  final _frames = StreamController<Map<String, dynamic>>.broadcast();
  final _state = StreamController<SocketStatus>.broadcast();

  Stream<Map<String, dynamic>> get frames => _frames.stream;
  Stream<SocketStatus> get connectionState => _state.stream;

  SocketStatus _current = SocketStatus.disconnected;
  SocketStatus get current => _current;

  void _setState(SocketStatus state) {
    if (_current == state) return;
    _current = state;
    if (!_state.isClosed) _state.add(state);
  }

  Future<void> connect({required String token, required String deviceId}) async {
    _token = token;
    _deviceId = deviceId;
    _closed = false;
    _awaitingToken = false;
    _attempt = 0;
    _refusals = 0;
    await _open();
  }

  /// Hands the socket a freshly rotated token.
  ///
  /// A connection that is open stays as it is: the token is asked for once, at
  /// `hello`. One that is waiting is tried now, because the server was just
  /// reached.
  Future<void> updateToken(String token) async {
    _token = token;
    if (_closed || _current == SocketStatus.mustUpdate) return;

    if (_awaitingToken) {
      _awaitingToken = false;
      if (_refusals > 1) return _scheduleReconnect();
      return _open();
    }
    if (_current == SocketStatus.disconnected && _deviceId != null) {
      _attempt = 0;
      await _open();
    }
  }

  /// The app came to the front, or somebody asked. A connection that is waiting
  /// is tried now, and one that looks open has to prove it.
  void wake() {
    if (_closed || _token == null || _awaitingToken) return;
    switch (_current) {
      case SocketStatus.mustUpdate:
        return;
      case SocketStatus.connected:
        _write({'t': 'ping', 'd': <String, dynamic>{}});
        _expectAnswer(proofWithin);
      case SocketStatus.connecting:
        final since = DateTime.now().difference(_openedAt ?? DateTime.now());
        if (since > proofWithin) unawaited(_open());
      case SocketStatus.disconnected:
        _attempt = 0;
        unawaited(_open());
    }
  }

  /// Closes the connection and opens another: a new `hello` says what changed,
  /// or the phone is on another network than the one this was opened over.
  void reopen() {
    if (_closed || _token == null || _awaitingToken) return;
    if (_current == SocketStatus.mustUpdate) return;
    _attempt = 0;
    unawaited(_open());
  }

  Future<void> _open() async {
    if (_closed || _token == null || _deviceId == null) return;

    _letGo();
    final turn = _turn;
    _openedAt = DateTime.now();
    _setState(SocketStatus.connecting);
    _expectAnswer(patience);

    final Wire wire;
    try {
      wire = await _openWire(Uri.parse(wsUrl));
    } catch (_) {
      if (turn == _turn) _onDisconnected();
      return;
    }
    if (turn != _turn) {
      _close(wire);
      return;
    }

    _wire = wire;
    _subscription = wire.frames.listen(
      (raw) {
        if (turn == _turn) _onData(raw);
      },
      onDone: () {
        if (turn == _turn) _onDisconnected();
      },
      onError: (Object _) {
        if (turn == _turn) _onDisconnected();
      },
      cancelOnError: true,
    );

    // The socket is not usable until `ready` comes back; `hello` must be first.
    final locale = _locale?.call();
    _write({
      't': 'hello',
      'd': {
        'v': protocolVersion,
        'token': _token,
        'device_id': _deviceId,
        if (locale != null) 'locale': locale,
      },
    });
  }

  void _onData(String raw) {
    if (onBytes != null) onBytes!(utf8.encode(raw).length);
    final Map<String, dynamic> frame;
    try {
      frame = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    _heard = true;
    if (_current == SocketStatus.connected) _answerTimer?.cancel();

    switch (frame['t']) {
      case 'error':
        final data = frame['d'];
        final code = data is Map ? data['code'] : null;
        // Both come as an error frame just before the server closes, so this is
        // the only place they can be seen.
        if (code == 'unauthorized') {
          _onRefused();
        } else if (code == 'update_required') {
          _letGo();
          _setState(SocketStatus.mustUpdate);
        }

      case 'ready':
        _attempt = 0;
        _refusals = 0;
        _answerTimer?.cancel();
        _startPing();
        _setState(SocketStatus.connected);
    }

    if (!_frames.isClosed) _frames.add(frame);
  }

  void _onRefused() {
    _refusals += 1;
    _awaitingToken = true;
    _letGo();
    _setState(SocketStatus.disconnected);

    final ask = onUnauthorized;
    if (ask == null) return;
    unawaited(ask().catchError((Object _) {}).whenComplete(() {
      // No new token came: there was no network, or the server is in trouble.
      if (!_awaitingToken || _closed) return;
      _awaitingToken = false;
      _scheduleReconnect();
    }));
  }

  void _onDisconnected() {
    _letGo();
    _setState(SocketStatus.disconnected);
    if (!_closed && !_awaitingToken) _scheduleReconnect();
  }

  /// Puts the present connection down, whatever state it is in.
  void _letGo() {
    _turn += 1;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _answerTimer?.cancel();
    final wire = _wire;
    _wire = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    if (wire != null) _close(wire);
  }

  void _close(Wire wire) => unawaited(wire.close().catchError((Object _) {}));

  /// 1 s, 2 s, 4 s … up to 30 s, each with up to 30% of chance in it so a cell
  /// tower coming back does not produce a synchronised reconnect stampede.
  static Duration waitBefore(int attempt, double chance) {
    const longest = 30000 / 1.3;
    final base = min(longest, 1000 * pow(2, min(attempt, 10)).toDouble());
    return Duration(milliseconds: (base * (1 + 0.3 * chance)).round());
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(waitBefore(_attempt, _chance.nextDouble()), _open);
    _attempt += 1;
  }

  void _expectAnswer(Duration within) {
    _answerTimer?.cancel();
    _answerTimer = Timer(within, _onDisconnected);
  }

  void _startPing() {
    _pingTimer?.cancel();
    _heard = true;
    _pingTimer = Timer.periodic(pingEvery, (_) {
      // A ping is always answered. Nothing since the last one means that the
      // other side is gone and nobody said so.
      if (!_heard) return _onDisconnected();
      _heard = false;
      _write({'t': 'ping', 'd': <String, dynamic>{}});
    });
  }

  /// Writes [frame] to the open connection. False when there is none; it is not
  /// kept for later.
  bool send(Map<String, dynamic> frame) =>
      _current == SocketStatus.connected && _write(frame);

  bool _write(Map<String, dynamic> frame) {
    final wire = _wire;
    if (wire == null) return false;
    try {
      final raw = jsonEncode(frame);
      wire.send(raw);
      if (onBytes != null) onBytes!(utf8.encode(raw).length);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> dispose() async {
    _closed = true;
    _letGo();
    unawaited(_frames.close());
    unawaited(_state.close());
  }
}
