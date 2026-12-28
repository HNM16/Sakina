/// What the demo's server holds between one request and the next, and where it
/// keeps it between one start and the next.
library;

import 'dart:typed_data';

import 'demo_world.dart';

/// Where the server writes down what happened, so that a chat that was read
/// stays read after the app was closed.
abstract interface class DemoMemory {
  Future<String?> read();
  Future<void> write(String value);

  /// A file somebody sent, by its key, and all of them forgotten.
  Future<void> keep(String key, Uint8List bytes);
  Future<Uint8List?> kept(String key);
  Future<void> letGo();
}

/// Kept for as long as the object lives: the tests.
class DemoMemoryInPlace implements DemoMemory {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;

  final Map<String, Uint8List> _files = {};

  @override
  Future<void> keep(String key, Uint8List bytes) async => _files[key] = bytes;

  @override
  Future<Uint8List?> kept(String key) async => _files[key];

  @override
  Future<void> letGo() async => _files.clear();
}

class DemoState {
  DemoState.fresh(DateTime now, {this.email = 'nekruz@example.com', this.deviceId}) {
    final world = demoWorld(now);
    chats.addAll(world.chats);
    final ms = now.millisecondsSinceEpoch;
    const day = Duration.millisecondsPerDay;
    devices = [
      device(deviceId ?? demoId(0x601), 'Redmi A3', ms, ms - day * 40, ms),
      device(demoId(0x602), 'Samsung A15', ms - day, ms - day * 40, ms - day * 40),
      device(demoId(0x603), 'Samsung A05', ms - day * 12, ms - day * 90, ms - day * 90),
    ];
  }

  /// Somebody who has an account since this moment: no name, no chats, and one
  /// phone.
  DemoState.newcomer(DateTime now, {this.email = 'new@example.com', this.deviceId})
      : name = '',
        username = null,
        about = null {
    // The rooms are there, and somebody new is in none of them.
    chats.addAll({
      for (final chat in demoWorld(now).chats.values)
        if (chat.kind == 'channel') chat.id: chat..leave(demoMe),
    });
    final ms = now.millisecondsSinceEpoch;
    devices = [device(deviceId ?? demoId(0x601), 'Redmi A3', ms, ms, ms)];
  }

  DemoState._();

  static Map<String, dynamic> device(
          String id, String name, int lastSeen, int created, int signedIn) =>
      {
        'id': id,
        'platform': 'android',
        'name': name,
        'last_seen_at': lastSeen,
        'created_at': created,
        'signed_in_at': signedIn,
      };

  String email = '';

  /// The id the phone signed in with.
  String? deviceId;

  bool signedIn = true;

  /// Why this phone's sign-in ended, and when, if it removed itself.
  String? endReason;
  int? endedAt;

  String name = 'Некруз Раҳимов';
  String? username = 'nekruz_r';
  String? about = 'Дар Маскав, то баҳор';
  String? photo;

  final Map<String, DemoChat> chats = {};

  /// The keys of the files that were sent up. The files are with [DemoMemory].
  final Set<String> uploads = {};
  late List<Map<String, dynamic>> devices;

  /// Blocked person to the moment of it.
  final Map<String, int> blocks = {};

  /// Reports sent, each as its reason and target.
  final Set<String> reports = {};

  /// Invitations, links and chats made so far.
  int made = 0;
  bool invited = false;
  int? invitedAt;
  int linkNumber = 1;
  int tokens = 0;

  /// Мадина writes once after the first sign-in.
  bool madinaWrites = false;

  /// The two messages of Оила that never left the phone are still to be put
  /// into its store.
  bool toSeed = false;

  /// How many answers each person has given.
  final Map<String, int> said = {};

  Map<String, dynamic> toJson() => {
        'email': email,
        'deviceId': deviceId,
        'signedIn': signedIn,
        'endReason': endReason,
        'endedAt': endedAt,
        'name': name,
        'username': username,
        'about': about,
        'photo': photo,
        'chats': [for (final chat in chats.values) chat.toJson()],
        'devices': devices,
        'blocks': blocks,
        'reports': reports.toList(),
        'uploads': uploads.toList(),
        'made': made,
        'invited': invited,
        'invitedAt': invitedAt,
        'linkNumber': linkNumber,
        'tokens': tokens,
        'madinaWrites': madinaWrites,
        'toSeed': toSeed,
        'said': said,
      };

  factory DemoState.fromJson(Map<String, dynamic> json) {
    final state = DemoState._()
      ..email = json['email'] as String
      ..deviceId = json['deviceId'] as String?
      ..signedIn = json['signedIn'] as bool
      ..endReason = json['endReason'] as String?
      ..endedAt = json['endedAt'] as int?
      ..name = json['name'] as String
      ..username = json['username'] as String?
      ..about = json['about'] as String?
      ..photo = json['photo'] as String?
      ..devices = [
        for (final d in json['devices'] as List) Map<String, dynamic>.from(d as Map),
      ]
      ..made = json['made'] as int
      ..invited = json['invited'] as bool
      ..invitedAt = json['invitedAt'] as int?
      ..linkNumber = json['linkNumber'] as int
      ..tokens = json['tokens'] as int
      ..madinaWrites = json['madinaWrites'] as bool
      ..toSeed = json['toSeed'] as bool;
    for (final c in json['chats'] as List) {
      final chat = DemoChat.fromJson(Map<String, dynamic>.from(c as Map));
      state.chats[chat.id] = chat;
    }
    state.blocks.addAll(Map<String, int>.from(json['blocks'] as Map));
    state.reports.addAll((json['reports'] as List).cast<String>());
    state.uploads.addAll((json['uploads'] as List? ?? const []).cast<String>());
    state.said.addAll(Map<String, int>.from(json['said'] as Map));
    return state;
  }
}
