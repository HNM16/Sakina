/// The people, rooms and saved messages of the demo, as they are in
/// docs/design/app/data/world.js. All of them are made up.
///
/// Every id is fixed, so that a second start finds the same people. Times are
/// laid against the real clock: what world.js calls today is today, and what it
/// calls yesterday is yesterday.
library;

import 'demo_pictures.dart' show demoSoundSize;

/// A real-looking UUID that is the same on every start.
String demoId(int n) =>
    '7a5e0000-0000-4000-8000-${n.toRadixString(16).padLeft(12, '0')}';

/// The signed-in person, Некруз Раҳимов.
final demoMe = demoId(1);

/// Someone of the ten, with what each of them says back.
class DemoPerson {
  DemoPerson(
    this.key,
    int number,
    this.name, {
    this.username,
    this.art,
    this.answers = const [],
  }) : id = demoId(number);

  /// The id of world.js.
  final String key;
  final String id;
  final String name;
  final String? username;

  /// The drawing that stands where a photograph will stand.
  final String? art;

  /// Said in turn, in the language this person writes in world.js, about the
  /// small things of the day.
  final List<String> answers;
}

final demoPeople = <DemoPerson>[
  DemoPerson('me', 1, 'Некруз Раҳимов', username: 'nekruz_r'),
  DemoPerson('ocha', 2, 'Оча', art: 'non', answers: const [
    'Ҳа, писарам, хондам.',
    'Имрӯз ҳаво хуб аст, дар ҳавлӣ нишастаем.',
    'Хӯрок хӯрдӣ? Гурусна нагард.',
    'Бобот салом гуфт.',
    'Чой дам кардам, ба ёдам омадӣ.',
    'Гармтар пӯш, хунук нахӯрӣ.',
  ]),
  DemoPerson('zarina', 3, 'Зарина Раҳимова', username: 'zarina_rah', art: 'lola', answers: const [
    'Хуб, фаҳмидам.',
    'Бегоҳ занг мезанам.',
    'Бачаҳо салом мегӯянд.',
  ]),
  DemoPerson('bobo', 4, 'Бобоҷон', answers: const [
    'Раҳмат, бачам.',
    'Ман хубам, ту чӣ хел?',
  ]),
  DemoPerson('farrukh', 5, 'Фаррух Назаров', username: 'farrukh_n', answers: const [
    'Ҳозир дар метро ҳастам.',
    'Хуб, майлаш.',
    'Баъди кор менависам.',
  ]),
  DemoPerson('madina', 6, 'Мадина', username: 'madina_s', answers: const [
    'Шуд, навиштам.',
    'Ҳозир бозор меравам, баъд менависам.',
  ]),
  DemoPerson('umed', 7, 'Умед Каримов', username: 'umed_k', art: 'kuh', answers: const [
    'Холодно, но терпимо.',
    'Понял, напишу вечером.',
    'Только что пообедал.',
  ]),
  DemoPerson('shahlo', 8, 'Шаҳло Ғафурова', username: 'shahlo_gh', answers: const [
    'Хуб, фардо мефиристам.',
    'Ман ҳам ҷустуҷӯ мекунам.',
  ]),
  DemoPerson('alisher', 9, 'Алишер', username: 'alisher_usto', answers: const [
    'Хорошо, понял.',
    'Перед сменой напомню.',
  ]),
  DemoPerson('jamshed', 10, 'Ҷамшед Қодиров', username: 'jamshed_q', answers: const [
    'Салом! Ҳоло банд ҳастам, баъдтар менависам.',
    'Хуб.',
  ]),
];

DemoPerson demoPerson(String key) => demoPeople.firstWhere((p) => p.key == key);

/// The ids of the rooms and of the direct chats, by the id of world.js.
final demoChatIds = <String, String>{
  'oila': demoId(0x101),
  'ocha': demoId(0x102),
  'mahalla': demoId(0x103),
  'zarina': demoId(0x104),
  'brigada': demoId(0x105),
  'umed': demoId(0x107),
  'sinf': demoId(0x108),
  'shahlo': demoId(0x109),
  'kitob': demoId(0x10a),
  // Not in the list at the start: the chat Мадина opens by writing herself.
  'madina': demoId(0x10b),
  // Not of world.js: a long one, to be scrolled.
  'long': demoId(0x10c),
};

/// The two messages of Оила that have not left the phone: they are kept by the
/// phone's own store, not by the server.
final demoWaiting = (
  clientId: demoId(0x2f01),
  text: 'Пулро бегоҳ мефиристам',
  time: (13, 5),
);
final demoFailed = (
  clientId: demoId(0x2f02),
  text: 'Ба бобо гӯед, ки ман хубам',
  time: (13, 6),
);

/// The word Мадина writes by herself, a little after the first sign-in.
const demoMadinaWrites = 'Салом! Рӯйхати бозорро дидӣ?';

/// The photos of people and rooms, by key, and the drawing each one is.
final demoPhotoKeys = <String, String>{
  'photo/${demoId(0x3001)}': 'non',
  'photo/${demoId(0x3002)}': 'lola',
  'photo/${demoId(0x3003)}': 'kuh',
  'photo/${demoId(0x3004)}': 'choynak',
};

String? demoPhotoKey(String? art) {
  if (art == null) return null;
  for (final entry in demoPhotoKeys.entries) {
    if (entry.value == art) return entry.key;
  }
  return null;
}

/// What one attachment of the world is made of. [wave] is how loud a voice
/// message is, slice after slice.
typedef DemoFile = ({String kind, int size, String? art, int seconds, List<int> wave});

/// Where the day stood when world.js was written.
const _worldNow = 13 * 60 + 7;

/// The earliest thing world.js has happen today, 08:10.
const _firstToday = 8 * 60 + 10;

/// Lays the clock times of world.js against [now].
class DemoClock {
  DemoClock(this.now);

  final DateTime now;

  /// A time of today keeps its distance from "now". Early in the morning, when
  /// there is not yet room for that, the distances shrink so that all of it
  /// still happened today.
  int today(int hour, int minute) {
    final midnight = DateTime(now.year, now.month, now.day);
    const span = (_worldNow - _firstToday) * 60 * 1000;
    final passed = now.difference(midnight).inMilliseconds;
    final room = passed < 1000 ? 1000 : passed;
    final scale = room < span ? (room * 0.99) / span : 1.0;
    final back = (_worldNow - (hour * 60 + minute)) * 60 * 1000;
    return now.millisecondsSinceEpoch - (back * scale).round();
  }

  int daysAgo(int days, int hour, int minute) =>
      DateTime(now.year, now.month, now.day - days, hour, minute)
          .millisecondsSinceEpoch;
}

/// One chat as the server holds it. Messages are kept in the shape the protocol
/// gives them.
class DemoChat {
  DemoChat({
    required this.id,
    required this.kind,
    this.title,
    this.username,
    this.description,
    this.avatarKey,
    this.role = 'member',
    Map<String, String>? members,
    this.subscribers,
    this.joined = true,
    this.muted = false,
    this.pinned = false,
  }) : members = members ?? <String, String>{};

  final String id;
  final String kind;
  String? title;
  String? username;
  String? description;
  String? avatarKey;

  /// My own role.
  String role;

  /// Who is in it and their roles. For a channel only those the reader sees.
  final Map<String, String> members;

  /// How many a channel has; null for everything else.
  int? subscribers;

  bool joined;
  bool muted;
  bool pinned;

  /// The last number at the moment the chat was put away, or null.
  int? archivedSeq;

  /// Takes a person out who was never in it.
  void leave(String id) {
    joined = false;
    muted = false;
    if (members.remove(id) != null && subscribers != null) subscribers = subscribers! - 1;
  }

  final List<Map<String, dynamic>> messages = [];
  int lastSeq = 0;
  int readUpTo = 0;
  int othersRead = 0;
  int changeSeq = 0;
  int hideSeq = 0;

  /// Whether people added from now on are shown what was written before them.
  bool openToNew = false;

  /// The messages I deleted for myself: number of the message to the number of
  /// that deletion.
  final Map<int, int> hidden = {};

  /// How many answers have been asked for here, so that they come in turn.
  int answered = 0;

  /// The moment the long chat was made at, or null for every other chat. Its
  /// first [demoLongLength] messages are made again from this and never written
  /// down: a server that wrote them all each time would hold the screen up.
  int? long;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'title': title,
        'username': username,
        'description': description,
        'avatarKey': avatarKey,
        'role': role,
        'members': members,
        'subscribers': subscribers,
        'joined': joined,
        'muted': muted,
        'pinned': pinned,
        'archivedSeq': archivedSeq,
        'messages': long == null
            ? messages
            : [for (final m in messages) if (m['seq'] as int > demoLongLength) m],
        'long': long,
        'lastSeq': lastSeq,
        'readUpTo': readUpTo,
        'othersRead': othersRead,
        'changeSeq': changeSeq,
        'hideSeq': hideSeq,
        'openToNew': openToNew,
        'hidden': {for (final e in hidden.entries) '${e.key}': e.value},
        'answered': answered,
      };

  factory DemoChat.fromJson(Map<String, dynamic> json) => DemoChat(
        id: json['id'] as String,
        kind: json['kind'] as String,
        title: json['title'] as String?,
        username: json['username'] as String?,
        description: json['description'] as String?,
        avatarKey: json['avatarKey'] as String?,
        role: json['role'] as String,
        members: Map<String, String>.from(json['members'] as Map),
        subscribers: json['subscribers'] as int?,
        joined: json['joined'] as bool,
        muted: json['muted'] as bool,
        pinned: json['pinned'] as bool,
      )
        ..archivedSeq = json['archivedSeq'] as int?
        ..long = json['long'] as int?
        ..messages.addAll([
          if (json['long'] case final int made) ...demoLongMessages(made),
          for (final m in json['messages'] as List)
            Map<String, dynamic>.from(m as Map),
        ])
        ..lastSeq = json['lastSeq'] as int
        ..readUpTo = json['readUpTo'] as int
        ..othersRead = json['othersRead'] as int
        ..changeSeq = json['changeSeq'] as int
        ..hideSeq = json['hideSeq'] as int
        ..openToNew = json['openToNew'] == true
        ..hidden.addAll({
          for (final e in (json['hidden'] as Map).entries)
            int.parse(e.key as String): e.value as int,
        })
        ..answered = json['answered'] as int;
}

/// How many messages the long chat has.
const demoLongLength = 500;

/// Said in turn in the long chat: a word, a line, a few lines, so that the rows
/// are as uneven as they are in life.
const _longSays = [
  ('alisher', 'Доброе утро'),
  ('umed', 'Доброе. Я уже на месте'),
  ('farrukh', 'Автобус стоит на мосту, буду минут через двадцать. Начинайте без меня'),
  ('me', 'Хорошо'),
  ('alisher', 'Доски привезли, но мокрые. Пусть полежат под навесом до завтра, иначе их '
      'поведёт, и всё придётся переделывать'),
  ('umed', 'Понял'),
  ('me', 'Я взял чай и хлеб на всех'),
  ('farrukh', 'Кто видел рулетку?'),
  ('umed', 'В синем ящике, под перчатками'),
  ('farrukh', 'Нашёл, спасибо'),
  ('alisher', 'На обед в час. Потом делаем вторую комнату: сначала потолок, потом стены, пол в '
      'последнюю очередь. Инструмент на ночь заносим внутрь'),
  ('me', 'Сделаю'),
  ('umed', 'Завтра обещают снег'),
];

/// The messages of the long chat, the last of them at [made].
List<Map<String, dynamic>> demoLongMessages(int made) => [
      for (var seq = 1; seq <= demoLongLength; seq++)
        {
          'id': demoId(0x1000000 + 0x10c * 1000 + seq),
          'client_id': demoId(0x2000000 + 0x10c * 1000 + seq),
          'chat_id': demoChatIds['long']!,
          'sender_id': demoPerson(_longSays[seq % _longSays.length].$1).id,
          'seq': seq,
          'payload': {'type': 'text', 'text': _longSays[seq % _longSays.length].$2},
          'created_at': made - (demoLongLength - seq) * 47 * 60 * 1000,
          'edited_at': null,
          'deleted_at': null,
        },
    ];

/// Loudness of the voice messages, one value in 0..31 per slice.
const _waveLong =
    '4 9 17 22 26 19 8 3 11 21 27 29 24 16 7 2 2 13 20 23 18 25 30 22 12 6 14 19 27 21 15 9 3 2 10 18 24 20 26 23 17 11 8 15 13 7 4 2';
const _waveShort =
    '2 7 15 23 28 26 20 12 5 3 9 18 16 22 27 31 24 17 10 4 2 8 14 21 19 25 18 13 9 6 12 16 11 8 5 3';

List<int> _wave(String values) => values.split(' ').map(int.parse).toList();

const _kb = 1024;

/// The world as it stands on [now]: the chats of world.js, the room that is not
/// joined among them, and the attachments its messages point at, by key. Their
/// bytes are made when they are first asked for, and are exactly `size` long.
({Map<String, DemoChat> chats, Map<String, DemoFile> files}) demoWorld(DateTime now) {
  final files = <String, DemoFile>{};
  final clock = DemoClock(now);
  final me = demoMe;
  String id(String key) => demoPerson(key).id;

  DemoChat room(
    String key,
    String kind, {
    String? title,
    String? username,
    String? description,
    String? art,
    String role = 'member',
    Map<String, String> members = const {},
    int? subscribers,
    bool joined = true,
    bool muted = false,
    bool pinned = false,
  }) =>
      DemoChat(
        id: demoChatIds[key]!,
        kind: kind,
        title: title,
        username: username,
        description: description,
        avatarKey: demoPhotoKey(art),
        role: role,
        members: {...members},
        subscribers: subscribers,
        joined: joined,
        muted: muted,
        pinned: pinned,
      );

  DemoChat direct(String key) => room(
        key,
        'direct',
        members: {me: 'member', id(key): 'member'},
      );

  Map<String, dynamic> add(DemoChat chat, String sender, int at, Map<String, dynamic> payload) {
    final seq = ++chat.lastSeq;
    final number = int.parse(chat.id.substring(chat.id.length - 3), radix: 16) * 1000 + seq;
    final message = <String, dynamic>{
      'id': demoId(0x1000000 + number),
      'client_id': demoId(0x2000000 + number),
      'chat_id': chat.id,
      'sender_id': sender,
      'seq': seq,
      'payload': payload,
      'created_at': at,
      'edited_at': null,
      'deleted_at': null,
    };
    chat.messages.add(message);
    return message;
  }

  Map<String, dynamic> text(String value, {int? reply}) => {
        'type': 'text',
        'text': value,
        if (reply != null) 'reply_to_seq': reply,
      };

  String keyFor(DemoChat chat, String kind, int number, String ext) =>
      'chat/${chat.id}/$kind/${demoId(0x4000 + number)}.$ext';

  Map<String, dynamic> voice(DemoChat chat, int number, int seconds, String waveform) {
    final key = keyFor(chat, 'file', number, 'wav');
    final wave = _wave(waveform);
    final size = demoSoundSize(seconds);
    files[key] = (kind: 'voice', size: size, art: null, seconds: seconds, wave: wave);
    return {
      'type': 'voice',
      'key': key,
      'duration_ms': seconds * 1000,
      'waveform': wave,
      'size': size,
    };
  }

  Map<String, dynamic> file(DemoChat chat, int number, String name, int size, {String? caption}) {
    final key = keyFor(chat, 'file', number, 'pdf');
    files[key] = (kind: 'pdf', size: size, art: null, seconds: 0, wave: const []);
    return {
      'type': 'media',
      'kind': 'file',
      'key': key,
      'mime': 'application/pdf',
      'size': size,
      'name': name,
      if (caption != null) 'caption': caption,
    };
  }

  Map<String, dynamic> photo(
    DemoChat chat,
    int number,
    String art,
    int size,
    int width,
    int height,
    String caption,
  ) {
    final key = keyFor(chat, 'image', number, 'png');
    final thumb = keyFor(chat, 'image', number + 0x100, 'png');
    files[key] = (kind: 'png', size: size, art: art, seconds: 0, wave: const []);
    files[thumb] = (kind: 'thumb', size: 12 * _kb, art: art, seconds: 0, wave: const []);
    return {
      'type': 'media',
      'kind': 'image',
      'key': key,
      'thumb_key': thumb,
      'mime': 'image/png',
      'size': size,
      'width': width,
      'height': height,
      'name': '$art.png',
      'caption': caption,
    };
  }

  final oila = room(
    'oila',
    'group',
    title: 'Оила',
    art: 'choynak',
    role: 'admin',
    pinned: true,
    members: {
      me: 'admin',
      id('zarina'): 'owner',
      id('ocha'): 'member',
      id('bobo'): 'member',
      id('farrukh'): 'member',
      id('madina'): 'member',
      id('jamshed'): 'member',
    },
  );
  add(oila, id('zarina'), clock.today(8, 10), {
    'type': 'system',
    'event': 'member_added',
    'meta': {'count': '1', 'first': id('jamshed')},
  });
  add(oila, id('zarina'), clock.today(8, 12), text('Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем'));
  add(oila, id('farrukh'), clock.today(8, 30), text('Мо видео занг мезанем, соати чанд?', reply: 2));
  add(oila, id('zarina'), clock.today(8, 31), text('Соати 7, бо вақти мо'));
  add(oila, me, clock.today(8, 44), text('То 5 аз кор мебароям, мерасам'));
  add(oila, id('bobo'), clock.today(8, 52), voice(oila, 1, 18, _waveShort));
  add(oila, id('madina'), clock.today(9, 15), file(oila, 2, 'рӯйхат_бозор.pdf', 180 * _kb));
  oila
    ..readUpTo = oila.lastSeq
    ..othersRead = oila.lastSeq;

  final ocha = direct('ocha');
  add(ocha, id('ocha'), clock.daysAgo(1, 20, 14), text('Нонатро хӯрдӣ?'));
  add(ocha, me, clock.daysAgo(1, 20, 20), text('Ҳа оча, ош пухтем бо бачаҳо'));
  add(ocha, id('ocha'), clock.daysAgo(1, 20, 31), voice(ocha, 3, 42, _waveLong));
  add(ocha, me, clock.daysAgo(1, 20, 33), text('Фардо занг мезанам, пас аз кор'));
  add(ocha, id('ocha'), clock.today(9, 2), text('Хайр писарам. Бобот пурсид, кай меоӣ'));
  add(ocha, id('ocha'), clock.today(12, 40),
      photo(ocha, 4, 'non', 240 * _kb, 960, 720, 'Имрӯз нон пухтам'));
  add(ocha, id('ocha'), clock.today(12, 41), text('Ба ту ҳам мефиристодам, агар мерасид'));
  ocha
    ..readUpTo = 5
    ..othersRead = 4;

  final mahalla = room(
    'mahalla',
    'channel',
    title: 'Маҳаллаи Гулистон',
    username: 'guliston_mahalla',
    description: 'Эълонҳои маҳалла: об, барқ, ҷамъомад.',
    subscribers: 184,
    muted: true,
    members: {me: 'member'},
  );
  // A channel speaks in its own name.
  add(mahalla, mahalla.id, clock.today(11, 0),
      text('Фардо аз соати 10 то 14 об намешавад. Лутфан захира кунед.'));
  add(mahalla, mahalla.id, clock.today(11, 5),
      photo(mahalla, 5, 'map', 410 * _kb, 960, 540, 'Дар ин кӯчаҳо об намешавад'));
  mahalla.readUpTo = 1;

  final zarina = direct('zarina');
  add(zarina, id('zarina'), clock.today(10, 18), voice(zarina, 6, 7, _waveShort));
  zarina.readUpTo = 1;

  final brigada = room(
    'brigada',
    'group',
    title: 'Бригада Химки',
    members: {
      me: 'member',
      id('alisher'): 'owner',
      id('farrukh'): 'member',
      id('umed'): 'member',
    },
  );
  // Fourteen wait to be read: the three of world.js and the day before them.
  const work = [
    ('alisher', 'Ребята, сегодня работаем до семи'),
    ('farrukh', 'Ок'),
    ('umed', 'Перчатки закончились, кто возьмёт?'),
    ('alisher', 'Я возьму'),
    ('farrukh', 'Обед в час, как обычно'),
    ('umed', 'Чай есть, термос у меня'),
    ('alisher', 'Второй этаж сегодня доделываем'),
    ('farrukh', 'Понял'),
    ('umed', 'Лестницу отнесли к воротам'),
    ('alisher', 'Спасибо'),
    ('farrukh', 'На улице холодно, одевайтесь теплее'),
  ];
  for (var i = 0; i < work.length; i++) {
    add(brigada, id(work[i].$1), clock.daysAgo(1, 16, 5 + i * 11), text(work[i].$2));
  }
  add(brigada, id('alisher'), clock.daysAgo(1, 18, 20),
      text('Завтра начинаем в 7:30, не в 8. Кран приедет раньше'));
  add(brigada, id('umed'), clock.daysAgo(1, 18, 22), text('Понял'));
  add(brigada, id('farrukh'), clock.daysAgo(1, 18, 25), text('Каски новые привезли?'));

  final umed = direct('umed');
  add(umed, me, clock.daysAgo(3, 19, 40), text('Дар Екатеринбург сард аст?'));
  umed
    ..readUpTo = 1
    ..othersRead = 1;

  final sinf = room(
    'sinf',
    'group',
    title: 'Синфи 11 «Б»',
    muted: true,
    members: {
      me: 'member',
      id('shahlo'): 'owner',
      id('jamshed'): 'admin',
      id('umed'): 'member',
      id('madina'): 'member',
    },
  );
  add(sinf, id('shahlo'), clock.daysAgo(4, 21, 10), text('Кӣ аксҳои солҳои мактабро дорад?'));
  sinf.readUpTo = 1;

  final shahlo = direct('shahlo');
  add(shahlo, id('shahlo'), clock.daysAgo(15, 17, 30), text('Раҳмат!'));
  shahlo.readUpTo = 1;

  final long = room(
    'long',
    'group',
    title: 'Проверка прокрутки',
    members: {
      me: 'member',
      id('alisher'): 'owner',
      id('farrukh'): 'member',
      id('umed'): 'member',
    },
  );
  long
    ..long = clock.daysAgo(2, 18, 0)
    ..messages.addAll(demoLongMessages(long.long!))
    ..lastSeq = demoLongLength
    ..readUpTo = demoLongLength
    ..othersRead = demoLongLength;

  final kitob = room(
    'kitob',
    'channel',
    title: 'Китобхонаи Зарина',
    username: 'zarina_kitob',
    description: 'Ҳар ҳафта як китоб.',
    subscribers: 37,
    joined: false,
    members: {id('zarina'): 'owner'},
  );

  return (
    chats: {
      for (final chat in [oila, ocha, mahalla, zarina, brigada, umed, sinf, shahlo, long, kitob])
        chat.id: chat,
    },
    files: files,
  );
}
