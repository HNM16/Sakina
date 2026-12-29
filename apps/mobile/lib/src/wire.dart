import 'package:web_socket_channel/web_socket_channel.dart';

/// One open connection that carries text both ways.
///
/// [SocketClient] knows the protocol and this knows the transport, so a server
/// that lives inside the app or inside a test can stand where the real one is.
abstract interface class Wire {
  /// What the other side sends. The stream ends when the connection ends.
  Stream<String> get frames;

  void send(String text);

  /// The number the connection was closed with, or null.
  int? get closeCode;

  Future<void> close();
}

typedef WireOpener = Future<Wire> Function(Uri address);

/// Opens a WebSocket. Completes once it is open, and with an error if it
/// cannot be opened.
Future<Wire> openWebSocket(Uri address) async {
  final channel = WebSocketChannel.connect(address);
  await channel.ready;
  return _WebSocketWire(channel);
}

class _WebSocketWire implements Wire {
  _WebSocketWire(this._channel);

  final WebSocketChannel _channel;

  @override
  late final Stream<String> frames =
      _channel.stream.where((data) => data is String).cast<String>();

  @override
  void send(String text) => _channel.sink.add(text);

  @override
  int? get closeCode => _channel.closeCode;

  @override
  Future<void> close() async => _channel.sink.close();
}
