import 'dart:convert';

/// Dart mirror of `packages/protocol`.
///
/// Hand-written because Flutter cannot import the TypeScript schemas. That
/// makes `docs/PROTOCOL.md` the single source of truth and these classes a copy
/// that has to be kept honest — the reason the plan swaps JSON for protobuf
/// around M2, once the frame set stops changing.

enum MessageState { pending, sent, failed }

class PublicUser {
  const PublicUser({
    required this.id,
    required this.displayName,
    this.username,
    this.avatarKey,
    this.kind = 'human',
  });

  final String id;
  final String displayName;
  final String? username;
  final String? avatarKey;
  final String kind;

  factory PublicUser.fromJson(Map<String, dynamic> json) => PublicUser(
        id: json['id'] as String,
        displayName: json['display_name'] as String,
        username: json['username'] as String?,
        avatarKey: json['avatar_key'] as String?,
        kind: json['kind'] as String? ?? 'human',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'username': username,
        'avatar_key': avatarKey,
        'kind': kind,
      };
}

class Message {
  const Message({
    required this.clientId,
    required this.chatId,
    required this.senderId,
    required this.payload,
    required this.createdAt,
    this.id,
    this.seq,
    this.state = MessageState.sent,
    this.editedAt,
    this.deleted = false,
    this.changeSeq = 0,
  });

  /// Generated on this device before the message is sent. Survives retries
  /// unchanged — it is what stops a resend from becoming a duplicate.
  final String clientId;
  final String chatId;
  final String senderId;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  /// Null until the server acks. Both are assigned server-side.
  final String? id;
  final int? seq;

  final MessageState state;

  /// When its words were last changed, or null.
  final DateTime? editedAt;

  /// True once it was deleted, for everybody or for this person. It keeps its
  /// number and its place, and nothing is drawn there.
  final bool deleted;

  /// The number of its last change among the changes of its chat, 0 for none.
  final int changeSeq;

  /// Whether [incoming] takes the place of [held], two copies of one message.
  ///
  /// They can arrive in either order. A deleted copy always stays, of two others
  /// the one changed later does, and only a copy from the same sender counts.
  static bool replaces(Message held, Message incoming) {
    if (held.senderId != incoming.senderId) return false;
    if (incoming.deleted) return true;
    if (held.deleted) return false;
    return incoming.changeSeq >= held.changeSeq;
  }

  String get type => payload['type'] as String? ?? 'text';
  String get text => payload['text'] as String? ?? '';

  bool get isMedia => type == 'media';
  bool get isVoice => type == 'voice';

  /// The file of an attachment that still has to be taken to storage, by its
  /// name in the folder of `MediaService`. It is a matter of this phone and is
  /// never sent; when the file is in storage, [mediaKey] is in its place.
  static const hereField = 'here';
  String? get here => payload[hereField] as String?;

  /// A forwarded file that is not on this phone: the key it is fetched under
  /// before it can be taken to storage anew. Never sent, like [hereField].
  static const fromField = 'from';
  String? get from => payload[fromField] as String?;

  /// It waits for its file, and cannot be sent before that.
  bool get waitsForFile => here != null || from != null;

  /// How loud a voice message is from its start to its end, 0 to 31 each. Empty
  /// when its phone said nothing.
  List<int> get waveform => [
        for (final n in payload['waveform'] as List? ?? const [])
          if (n is num) n.toInt().clamp(0, 31),
      ];

  /// The `seq` of the message this one answers, or null.
  ///
  /// seq rather than id because it is per-chat and gapless, so resolving a
  /// quote is a lookup in the list already in memory. A quote whose target is
  /// not loaded renders as unavailable rather than failing — the reply is still
  /// a real message.
  int? get replyToSeq => (payload['reply_to_seq'] as num?)?.toInt();

  /// image | video | file, decided by the SERVER from the mime type. A client
  /// that trusted its own guess here would render an executable as a photo.
  String get mediaKind => payload['kind'] as String? ?? 'file';
  String? get mediaKey => payload['key'] as String?;
  String? get thumbKey => payload['thumb_key'] as String?;
  String? get mediaName => payload['name'] as String?;
  String? get caption => payload['caption'] as String?;
  int get mediaSize => (payload['size'] as num?)?.toInt() ?? 0;
  int? get durationMs => (payload['duration_ms'] as num?)?.toInt();
  double? get mediaWidth => (payload['width'] as num?)?.toDouble();
  double? get mediaHeight => (payload['height'] as num?)?.toDouble();

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        clientId: json['client_id'] as String,
        chatId: json['chat_id'] as String,
        senderId: json['sender_id'] as String,
        payload: Map<String, dynamic>.from(json['payload'] as Map),
        createdAt: DateTime.fromMillisecondsSinceEpoch(json['created_at'] as int),
        id: json['id'] as String?,
        seq: json['seq'] as int?,
        editedAt: _time(json['edited_at']),
        deleted: json['deleted_at'] != null,
        changeSeq: (json['change_seq'] as num?)?.toInt() ?? 0,
      );

  static DateTime? _time(Object? ms) =>
      ms is num ? DateTime.fromMillisecondsSinceEpoch(ms.toInt()) : null;

  Map<String, dynamic> toRow() => {
        'client_id': clientId,
        'chat_id': chatId,
        'sender_id': senderId,
        'payload_json': jsonEncode(payload),
        'created_at': createdAt.millisecondsSinceEpoch,
        'id': id,
        'seq': seq,
        'state': state.name,
        'edited_at': editedAt?.millisecondsSinceEpoch,
        'deleted': deleted ? 1 : 0,
        'change_seq': changeSeq,
      };

  factory Message.fromRow(Map<String, dynamic> row) => Message(
        clientId: row['client_id'] as String,
        chatId: row['chat_id'] as String,
        senderId: row['sender_id'] as String,
        payload: Map<String, dynamic>.from(
          jsonDecode(row['payload_json'] as String) as Map,
        ),
        createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
        id: row['id'] as String?,
        seq: row['seq'] as int?,
        state: MessageState.values.firstWhere(
          (s) => s.name == row['state'],
          orElse: () => MessageState.sent,
        ),
        editedAt: _time(row['edited_at']),
        deleted: row['deleted'] == 1,
        changeSeq: (row['change_seq'] as int?) ?? 0,
      );

  Message copyWith({
    String? id,
    int? seq,
    MessageState? state,
    DateTime? createdAt,
    Map<String, dynamic>? payload,
    bool? deleted,
  }) =>
      Message(
        clientId: clientId,
        chatId: chatId,
        senderId: senderId,
        payload: payload ?? this.payload,
        createdAt: createdAt ?? this.createdAt,
        id: id ?? this.id,
        seq: seq ?? this.seq,
        state: state ?? this.state,
        editedAt: editedAt,
        deleted: deleted ?? this.deleted,
        changeSeq: changeSeq,
      );
}

class ChatSummary {
  const ChatSummary({
    required this.id,
    required this.kind,
    required this.lastSeq,
    required this.readUpToSeq,
    required this.members,
    this.memberCount = 0,
    this.role = 'member',
    this.canPost = true,
    this.username,
    this.description,
    this.title,
    this.lastMessage,
    int? unread,
    this.othersReadUpToSeq = 0,
    this.changeSeq = 0,
    this.hideSeq = 0,
    this.historyAfterSeq = 0,
    this.newMembersSeeHistory = false,
    this.muted = false,
    this.pinned = false,
    this.archived = false,
    this.blocked = false,
    this.answered = false,
    this.stranger = false,
    this.avatarKey,
  }) : unread = unread ?? (lastSeq > readUpToSeq ? lastSeq - readUpToSeq : 0);

  final String id;
  final String kind;
  final int lastSeq;
  final int readUpToSeq;

  /// Messages waiting to be read, as the server counts them: written by others
  /// and still there. A server that does not count them leaves it to the two
  /// numbers above.
  final int unread;

  /// How far the other side has read. In a direct chat the other person, in a
  /// group whoever of the others has read furthest, 0 in a channel.
  final int othersReadUpToSeq;

  /// Changes of messages in this chat, and messages this person deleted for
  /// themselves here, so far.
  final int changeSeq;
  final int hideSeq;

  /// The chat starts for this person after this message, 0 when they are shown
  /// all of it.
  final int historyAfterSeq;

  /// Whether people added to a group from now on are shown what was written
  /// before they came. Its owner chooses.
  final bool newMembersSeeHistory;

  /// This person's own settings for the chat.
  final bool muted;
  final bool pinned;
  final bool archived;

  /// True in a direct chat with somebody this person has blocked.
  final bool blocked;

  /// This person has written here, as far as this phone knows.
  final bool answered;

  /// Somebody wrote here first and this person has never answered. Only known
  /// when the whole chat is on the phone, and false until then.
  final bool stranger;

  /// Names the picture of a group or a channel, null for none.
  final String? avatarKey;

  /// A sample, not the whole list — a channel's subscribers are not shipped in
  /// the chat list. [memberCount] is the real number.
  final List<PublicUser> members;
  final int memberCount;

  /// owner | admin | member, for the signed-in user.
  final String role;

  /// Whether this user may post here. False for a channel subscriber.
  ///
  /// The server sends it so the composer can be hidden rather than shown and
  /// then rejected. It is never the enforcement — the server re-checks on every
  /// send, and this field being wrong costs a confusing error, not a leak.
  final bool canPost;

  final String? username;
  final String? description;
  final String? title;
  final Message? lastMessage;

  bool get isDirect => kind == 'direct';
  bool get isGroup => kind == 'group';
  bool get isChannel => kind == 'channel';
  bool get isAdmin => role == 'owner' || role == 'admin';

  factory ChatSummary.fromJson(Map<String, dynamic> json) => ChatSummary(
        id: json['id'] as String,
        kind: json['kind'] as String,
        lastSeq: json['last_seq'] as int,
        readUpToSeq: json['read_up_to_seq'] as int,
        members: (json['members'] as List<dynamic>)
            .map((m) => PublicUser.fromJson(Map<String, dynamic>.from(m as Map)))
            .toList(),
        memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
        role: json['role'] as String? ?? 'member',
        canPost: json['can_post'] as bool? ?? true,
        username: json['username'] as String?,
        description: json['description'] as String?,
        title: json['title'] as String?,
        lastMessage: json['last_message'] == null
            ? null
            : Message.fromJson(Map<String, dynamic>.from(json['last_message'] as Map)),
        unread: (json['unread'] as num?)?.toInt(),
        othersReadUpToSeq: (json['others_read_up_to_seq'] as num?)?.toInt() ?? 0,
        changeSeq: (json['change_seq'] as num?)?.toInt() ?? 0,
        hideSeq: (json['hide_seq'] as num?)?.toInt() ?? 0,
        historyAfterSeq: (json['history_after_seq'] as num?)?.toInt() ?? 0,
        newMembersSeeHistory: json['new_members_see_history'] as bool? ?? false,
        muted: json['muted'] as bool? ?? false,
        pinned: json['pinned'] as bool? ?? false,
        archived: json['archived'] as bool? ?? false,
        blocked: json['blocked'] as bool? ?? false,
        avatarKey: json['avatar_key'] as String?,
      );

  Map<String, dynamic> toRow() => {
        'id': id,
        'kind': kind,
        'title': title,
        'last_seq': lastSeq,
        'read_up_to_seq': readUpToSeq,
        'members_json': jsonEncode(members.map((m) => m.toJson()).toList()),
        'member_count': memberCount,
        'role': role,
        // SQLite has no boolean; 1/0 and back.
        'can_post': canPost ? 1 : 0,
        'username': username,
        'description': description,
        'unread': unread,
        'others_read_up_to_seq': othersReadUpToSeq,
        'change_seq': changeSeq,
        'hide_seq': hideSeq,
        'history_after_seq': historyAfterSeq,
        'new_members_see_history': newMembersSeeHistory ? 1 : 0,
        'muted': muted ? 1 : 0,
        'pinned': pinned ? 1 : 0,
        'archived': archived ? 1 : 0,
        'blocked': blocked ? 1 : 0,
        'avatar_key': avatarKey,
      };

  /// [members] when they were decoded already.
  factory ChatSummary.fromRow(
    Map<String, dynamic> row, {
    Message? lastMessage,
    List<PublicUser>? members,
  }) =>
      ChatSummary(
        id: row['id'] as String,
        kind: row['kind'] as String,
        lastSeq: row['last_seq'] as int,
        readUpToSeq: row['read_up_to_seq'] as int,
        members: members ?? membersFrom(row['members_json'] as String),
        memberCount: (row['member_count'] as int?) ?? 0,
        role: row['role'] as String? ?? 'member',
        canPost: (row['can_post'] as int?) != 0,
        username: row['username'] as String?,
        description: row['description'] as String?,
        title: row['title'] as String?,
        lastMessage: lastMessage,
        unread: row['unread'] as int?,
        othersReadUpToSeq: (row['others_read_up_to_seq'] as int?) ?? 0,
        changeSeq: (row['change_seq'] as int?) ?? 0,
        hideSeq: (row['hide_seq'] as int?) ?? 0,
        historyAfterSeq: (row['history_after_seq'] as int?) ?? 0,
        newMembersSeeHistory: row['new_members_see_history'] == 1,
        muted: row['muted'] == 1,
        pinned: row['pinned'] == 1,
        archived: row['archived'] == 1,
        blocked: row['blocked'] == 1,
        answered: row['answered'] == 1,
        stranger: row['stranger'] == 1,
        avatarKey: row['avatar_key'] as String?,
      );

  static List<PublicUser> membersFrom(String json) => (jsonDecode(json) as List<dynamic>)
      .map((m) => PublicUser.fromJson(Map<String, dynamic>.from(m as Map)))
      .toList();
}

/// What somebody typed in a chat and did not send.
class Draft {
  const Draft({required this.text, this.replyToSeq, required this.at, this.voiceMs});

  final String text;

  /// The message it answers.
  final int? replyToSeq;
  final DateTime at;

  /// How long the recording is that waits in the chat, when one does.
  final int? voiceMs;
}

/// A recording that waits in a chat to be listened to and sent. Its sound is the
/// file with this name among the recordings of the phone.
class Recording {
  const Recording({
    required this.chatId,
    required this.file,
    required this.durationMs,
    required this.loudness,
    required this.at,
  });

  factory Recording.fromJson(Map<String, dynamic> json) => Recording(
        chatId: json['chat_id'] as String,
        file: json['file'] as String,
        durationMs: json['duration_ms'] as int,
        loudness: List<int>.from(json['loudness'] as List<dynamic>),
        at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
      );

  final String chatId;
  final String file;
  final int durationMs;
  final List<int> loudness;
  final DateTime at;

  Recording into(String chatId) => Recording(
        chatId: chatId,
        file: file,
        durationMs: durationMs,
        loudness: loudness,
        at: at,
      );

  Map<String, Object> toJson() => {
        'chat_id': chatId,
        'file': file,
        'duration_ms': durationMs,
        'loudness': loudness,
        'at': at.millisecondsSinceEpoch,
      };
}
