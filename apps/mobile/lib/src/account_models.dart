/// What the server says about people, about your own account, and about what
/// you have reported. The shapes are those of `docs/PROTOCOL.md`.
///
/// Every text a person wrote (a name, "about", a description, the name of a
/// phone) is kept as plain text, exactly as the server gave it.
library;

import 'api_exception.dart';
import 'models.dart';

/// One object of an answer, read with [read]. An answer that cannot be read is
/// an [ApiException] with the code `bad_answer`.
T readAnswer<T>(Object? raw, T Function(Map<String, dynamic> json) read) {
  try {
    return read(Map<String, dynamic>.from(raw as Map));
  } catch (_) {
    throw const ApiException('bad_answer', 'the answer could not be read');
  }
}

/// A list of an answer. An entry that cannot be read is left out, and the rest
/// stay; an answer with no list at all is `bad_answer`.
List<T> readList<T>(Object? raw, T Function(Map<String, dynamic> json) read) {
  if (raw is! List) {
    throw const ApiException('bad_answer', 'the answer has no list');
  }
  final out = <T>[];
  for (final entry in raw) {
    try {
      out.add(read(Map<String, dynamic>.from(entry as Map)));
    } catch (_) {
      // Left out.
    }
  }
  return out;
}

DateTime _time(Object? ms) => DateTime.fromMillisecondsSinceEpoch((ms as num).toInt());

DateTime? _timeOrNull(Object? ms) => ms == null ? null : _time(ms);

/// One person, as found by @name or by their link, or opened from a chat.
class PersonCard {
  const PersonCard({
    required this.id,
    required this.displayName,
    this.username,
    this.about,
    this.avatarKey,
    this.blocked = false,
    this.blockedAt,
  });

  /// What a new direct chat takes as `peer_id`.
  final String id;

  /// `''` for somebody who has given no name yet.
  final String displayName;
  final String? username;
  final String? about;

  /// Null when there is no photo, and when you may not see it.
  final String? avatarKey;

  /// You have blocked this person.
  final bool blocked;

  /// When, in the list of blocked people only.
  final DateTime? blockedAt;

  factory PersonCard.fromJson(Map<String, dynamic> json) => PersonCard(
        id: json['id'] as String,
        displayName: json['display_name'] as String,
        username: json['username'] as String?,
        about: json['about'] as String?,
        avatarKey: json['avatar_key'] as String?,
        blocked: json['blocked'] == true,
        blockedAt: _timeOrNull(json['blocked_at']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'username': username,
        'about': about,
        'avatar_key': avatarKey,
        'blocked': blocked,
        'blocked_at': blockedAt?.millisecondsSinceEpoch,
      };

  PersonCard as({PublicUser? user, bool? blocked}) => PersonCard(
        id: id,
        displayName: user?.displayName ?? displayName,
        username: user == null ? username : user.username,
        about: about,
        avatarKey: user == null ? avatarKey : user.avatarKey,
        blocked: blocked ?? this.blocked,
        blockedAt: blockedAt,
      );
}

/// A channel as found by its @name.
class ChannelCard {
  const ChannelCard({
    required this.id,
    required this.username,
    this.title,
    this.description,
    this.memberCount = 0,
    this.avatarKey,
  });

  final String id;
  final String? title;
  final String username;
  final String? description;
  final int memberCount;
  final String? avatarKey;

  factory ChannelCard.fromJson(Map<String, dynamic> json) => ChannelCard(
        id: json['id'] as String,
        username: json['username'] as String,
        title: json['title'] as String?,
        description: json['description'] as String?,
        memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
        avatarKey: json['avatar_key'] as String?,
      );
}

/// What a link or an @name leads to.
sealed class LinkTarget {
  const LinkTarget();

  /// Reads `{ "kind": "person", "user": … }` and `{ "kind": "channel", "chat": … }`.
  factory LinkTarget.fromJson(Map<String, dynamic> json) => switch (json['kind']) {
        'person' => PersonTarget(
            PersonCard.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
          ),
        'channel' => ChannelTarget(
            ChannelCard.fromJson(Map<String, dynamic>.from(json['chat'] as Map)),
          ),
        _ => throw const FormatException('a kind this app does not know'),
      };
}

class PersonTarget extends LinkTarget {
  const PersonTarget(this.person);
  final PersonCard person;
}

class ChannelTarget extends LinkTarget {
  const ChannelTarget(this.channel);
  final ChannelCard channel;
}

enum NameState { free, taken, yours }

/// Whether an @name can be had.
class NameStatus {
  const NameStatus({required this.username, required this.state});

  /// As the server reads what was typed; this is the one to show and to save.
  final String username;
  final NameState state;

  factory NameStatus.fromJson(Map<String, dynamic> json) => NameStatus(
        username: json['username'] as String,
        state: NameState.values.byName(json['status'] as String),
      );
}

enum ReportReason {
  spam('spam'),
  fraud('fraud'),
  abuse('abuse'),
  other('other'),
  sexual('sexual'),
  childHarm('child_harm');

  const ReportReason(this.wire);

  /// The word the server takes.
  final String wire;
}

/// What a report is about.
sealed class ReportTarget {
  const ReportTarget();
  const factory ReportTarget.person(String id) = ReportedPerson;

  /// A group or a channel.
  const factory ReportTarget.room(String id) = ReportedRoom;
  const factory ReportTarget.message({required String chatId, required int seq}) =
      ReportedMessage;

  Map<String, Object> toJson();
}

class ReportedPerson extends ReportTarget {
  const ReportedPerson(this.id);
  final String id;

  @override
  Map<String, Object> toJson() => {'kind': 'user', 'id': id};
}

class ReportedRoom extends ReportTarget {
  const ReportedRoom(this.id);
  final String id;

  @override
  Map<String, Object> toJson() => {'kind': 'chat', 'id': id};
}

class ReportedMessage extends ReportTarget {
  const ReportedMessage({required this.chatId, required this.seq});
  final String chatId;
  final int seq;

  @override
  Map<String, Object> toJson() => {'kind': 'message', 'chat_id': chatId, 'seq': seq};
}

class ReportDraft {
  const ReportDraft({required this.reason, required this.target});
  final ReportReason reason;
  final ReportTarget target;

  Map<String, Object> toJson() => {'reason': reason.wire, 'target': target.toJson()};
}

/// The team's two answers: it looked and acted, or it looked and it stays.
enum ReportOutcome { acted, stays }

/// One of your reports that has been answered.
class ReportEntry {
  const ReportEntry({
    required this.id,
    required this.outcome,
    required this.reportedAt,
    required this.closedAt,
  });

  final String id;
  final ReportOutcome outcome;
  final DateTime reportedAt;
  final DateTime closedAt;

  factory ReportEntry.fromJson(Map<String, dynamic> json) => ReportEntry(
        id: json['id'] as String,
        outcome: ReportOutcome.values.byName(json['outcome'] as String),
        reportedAt: _time(json['reported_at']),
        closedAt: _time(json['closed_at']),
      );
}

/// One phone signed in to your account.
class DeviceEntry {
  const DeviceEntry({
    required this.id,
    required this.platform,
    required this.name,
    required this.createdAt,
    this.lastSeenAt,
    this.signedInAt,
  });

  /// For the phone that asked, its own device id. For every other phone, an id
  /// made for this list, which serves to sign it out and nowhere else.
  final String id;

  /// 'android', 'ios' or 'web'.
  final String platform;

  /// As that phone gave it; may be empty.
  final String name;
  final DateTime createdAt;
  final DateTime? lastSeenAt;
  final DateTime? signedInAt;

  /// Whether this entry is the phone whose own device id is [ownDeviceId].
  bool isPhone(String ownDeviceId) => id.toLowerCase() == ownDeviceId.toLowerCase();

  factory DeviceEntry.fromJson(Map<String, dynamic> json) => DeviceEntry(
        id: json['id'] as String,
        platform: json['platform'] as String,
        name: json['name'] as String? ?? '',
        createdAt: _time(json['created_at']),
        lastSeenAt: _timeOrNull(json['last_seen_at']),
        signedInAt: _timeOrNull(json['signed_in_at']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'platform': platform,
        'name': name,
        'created_at': createdAt.millisecondsSinceEpoch,
        'last_seen_at': lastSeenAt?.millisecondsSinceEpoch,
        'signed_in_at': signedInAt?.millisecondsSinceEpoch,
      };
}

/// An address or number the account signs in with.
class IdentityEntry {
  const IdentityEntry({required this.kind, required this.value, required this.verified});

  /// 'email' or 'phone'.
  final String kind;
  final String value;
  final bool verified;

  factory IdentityEntry.fromJson(Map<String, dynamic> json) => IdentityEntry(
        kind: json['kind'] as String,
        value: json['value'] as String,
        verified: json['verified'] == true,
      );

  Map<String, dynamic> toJson() => {'kind': kind, 'value': value, 'verified': verified};
}

/// Your own account.
class Me {
  const Me({required this.user, this.about, this.devices, this.identities});

  final PublicUser user;
  final String? about;

  /// Null in the answer to a change, which carries no lists: keep the ones
  /// from the last `me()`.
  final List<DeviceEntry>? devices;
  final List<IdentityEntry>? identities;

  factory Me.fromJson(Map<String, dynamic> json) {
    final user = Map<String, dynamic>.from(json['user'] as Map);
    return Me(
      user: PublicUser.fromJson(user),
      about: user['about'] as String?,
      devices: json['devices'] == null
          ? null
          : readList(json['devices'], DeviceEntry.fromJson),
      identities: json['identities'] == null
          ? null
          : readList(json['identities'], IdentityEntry.fromJson),
    );
  }

  Map<String, dynamic> toJson() => {
        'user': {...user.toJson(), 'about': about},
        if (devices != null) 'devices': [for (final device in devices!) device.toJson()],
        if (identities != null)
          'identities': [for (final identity in identities!) identity.toJson()],
      };
}

/// An invitation of yours.
class Invite {
  const Invite({required this.code, required this.remainingUses, this.note, this.createdAt});

  final String code;
  final int remainingUses;
  final String? note;

  /// In the list only.
  final DateTime? createdAt;

  factory Invite.fromJson(Map<String, dynamic> json) => Invite(
        code: json['code'] as String,
        remainingUses: (json['remaining_uses'] as num).toInt(),
        note: json['note'] as String?,
        createdAt: _timeOrNull(json['created_at']),
      );

  Map<String, dynamic> toJson() => {
        'code': code,
        'remaining_uses': remainingUses,
        'note': note,
        'created_at': createdAt?.millisecondsSinceEpoch,
      };
}

/// How this person came to Sakina, as their sign-in on this phone said it.
class Arrival {
  const Arrival({this.newcomer = false, this.invitedBy});

  /// The account was made on this phone, and has written to nobody yet.
  final bool newcomer;

  /// Whose invitation it was.
  final PublicUser? invitedBy;

  factory Arrival.fromJson(Map<String, dynamic> json) => Arrival(
        newcomer: json['newcomer'] == true,
        invitedBy: json['invited_by'] is Map
            ? PublicUser.fromJson(Map<String, dynamic>.from(json['invited_by'] as Map))
            : null,
      );

  Map<String, dynamic> toJson() => {
        'newcomer': newcomer,
        'invited_by': invitedBy?.toJson(),
      };
}

/// Somebody in a group or a channel, and what they are there: 'owner', 'admin'
/// or 'member'.
class ChatMember {
  const ChatMember({required this.user, required this.role});

  final PublicUser user;
  final String role;

  factory ChatMember.fromJson(Map<String, dynamic> json) => ChatMember(
        user: PublicUser.fromJson(json),
        role: json['role'] as String? ?? 'member',
      );
}
