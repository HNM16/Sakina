import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What a phone is connected with. [unknown] until it has said.
enum NetworkKind { unknown, none, wifi, mobile }

/// The network the phone is on, as the phone itself says it.
///
/// It says what there is, not whether our server can be reached over it: the
/// socket finds that out. The other half is in android/ and ios/, on the
/// channel 'sakina/network', and speaks the protocol of an `EventChannel`.
class PhoneNetwork extends ChangeNotifier {
  /// Listens at once. On a machine without a native half nothing ever comes and
  /// the kind stays [NetworkKind.unknown].
  PhoneNetwork() {
    ServicesBinding.instance.defaultBinaryMessenger.setMessageHandler(_name, (data) async {
      if (data == null) return null;
      try {
        heard(_codec.decodeEnvelope(data));
      } on PlatformException catch (err) {
        debugPrint('the network was not told (${err.code})');
      }
      return null;
    });
    unawaited(_listen());
  }

  /// Says nothing by itself: [heard] is called instead. For the tests.
  @visibleForTesting
  PhoneNetwork.silent([this._kind = NetworkKind.unknown]);

  static const _name = 'sakina/network';
  static const _codec = StandardMethodCodec();

  NetworkKind _kind = NetworkKind.unknown;
  NetworkKind get kind => _kind;

  bool _disposed = false;

  Future<void> _listen() async {
    try {
      await const MethodChannel(_name).invokeMethod<void>('listen');
    } catch (err) {
      debugPrint('nobody says which network this is (${err.runtimeType})');
    }
  }

  /// A word from the phone: 'none', 'wifi' or 'mobile'. The listeners also hear
  /// of a change from one Wi-Fi to another, which the phone says by saying the
  /// same word again: a connection made over the first is worth nothing now.
  void heard(Object? word) {
    if (_disposed) return;
    _kind = NetworkKind.values.firstWhere((k) => k.name == word, orElse: () => NetworkKind.unknown);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
