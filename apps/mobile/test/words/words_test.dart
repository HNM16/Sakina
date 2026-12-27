import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/l10n_screens.dart';

const ru = L10n(Locale('ru'));
const tg = L10n(Locale('tg'));
const en = L10n(Locale('en'));
const all = [ru, tg, en];

/// The words of the screens that are not in the prototype.
const ownKeys = '''
sign_in_subtitle email_title email_hint email_invalid code_sent_to invite_hint continue
code_title code_hint calls_empty_title calls_empty_body explore_empty_title explore_empty_body
profile_unnamed profile_copy_id profile_id_copied no_chats message_hint connecting offline
typing peer_id_hint push_new_message join_channel group_name channel_name channel_name_hint
chat_description chat_description_hint channel_handle channel_handle_help
channel_handle_invalid channel_private_note members subscribers add_by_id no_one_yet create
read_only_channel attachment from_camera from_gallery system_event loading
message_unavailable someone
''';

/// The keys of the seams that are not in the prototype, with their places.
const newKeys = <String, Set<String>>{
  'app.not_sent_again': {},
  'app.not_kept': {},
  'app.file_failed': {},
  'app.file_cannot_open': {'name'},
  'app.big_file': {'size'},
  'app.first_list_failed': {},
  'app.close_reply': {},
  'app.photo_from': {'name'},
  'app.video_from': {'name'},
  'app.file_from': {'name', 'file'},
  'app.sys_group_created': {'by'},
  'app.sys_channel_renamed': {'title'},
  'app.sys_other': {},
  'app.push_channel': {},
  'app.push_channel_about': {},
  'app.reply_to': {'name'},
};

/// Which form Russian takes, told by the last two digits alone.
String russian(int count, String one, String few, String many) {
  final end = count % 100;
  if (const [1, 21, 31, 41, 51, 61, 71, 81, 91].contains(end)) return one;
  if (const [2, 3, 4, 22, 23, 24, 32, 33, 34, 42, 43, 44, 52, 53, 54, 62, 63, 64, 72, 73, 74, 82, 83, 84, 92, 93, 94]
      .contains(end)) {
    return few;
  }
  return many;
}

void main() {
  group('counts', () {
    final counts = [for (var i = 0; i <= 125; i++) i, 1001];

    test('members in Russian, Tajik and English', () {
      for (final c in counts) {
        expect(ru.n('people.n.members', c),
            '$c ${russian(c, 'участник', 'участника', 'участников')}');
        expect(tg.n('people.n.members', c), '$c аъзо');
        expect(en.n('people.n.members', c), '$c ${c == 1 ? 'member' : 'members'}');
      }
    });

    test('subscribers in Russian, Tajik and English', () {
      for (final c in counts) {
        expect(ru.n('people.n.subscribers', c),
            '$c ${russian(c, 'подписчик', 'подписчика', 'подписчиков')}');
        expect(tg.n('people.n.subscribers', c), '$c обуначӣ');
        expect(en.n('people.n.subscribers', c), '$c ${c == 1 ? 'subscriber' : 'subscribers'}');
      }
    });

    test('the ones that are easy to get wrong', () {
      String say(int c) => ru.n('people.n.members', c);
      expect(say(1), '1 участник');
      expect(say(2), '2 участника');
      expect(say(5), '5 участников');
      expect(say(11), '11 участников');
      expect(say(12), '12 участников');
      expect(say(21), '21 участник');
      expect(say(112), '112 участников');
      expect(say(122), '122 участника');
    });

    test('thousands are held apart from 10 000, by a no-break space', () {
      expect(ru.n('people.n.members', 9999), '9999 участников');
      expect(ru.n('people.n.members', 10000), '10\u00a0000 участников');
      expect(en.n('people.n.subscribers', 1234567), '1\u00a0234\u00a0567 subscribers');
      expect(tg.n('people.n.subscribers', 100000), '100\u00a0000 обуначӣ');
    });

    test('a key nobody has comes back as it is', () {
      expect(ru.n('people.n.boats', 3), 'people.n.boats');
    });
  });

  group('places', () {
    test('are filled from the values', () {
      expect(ru.t('app.reply_to', {'name': 'Мадина'}), 'Ответ: Мадина');
      expect(tg.t('app.file_from', {'name': 'Умед', 'file': 'а.pdf'}), 'Умед: файли а.pdf');
      expect(en.t('conversations.sys_added', {'by': 'Ocha', 'who': 'Zarina'}), 'Ocha added Zarina');
    });

    test('braces inside a value stay as they are', () {
      expect(en.t('app.reply_to', {'name': '{name} {x}'}), 'Reply to {name} {x}');
    });

    test('a missing value and a value too many fail in a debug build', () {
      expect(() => ru.t('app.reply_to'), throwsA(isA<AssertionError>()));
      expect(() => ru.t('app.reply_to', {'name': 'а', 'who': 'б'}), throwsA(isA<AssertionError>()));
      expect(() => ru.t('kit.back', {'name': 'а'}), throwsA(isA<AssertionError>()));
      expect(() => ru.n('people.n.members', 2, {'who': 'б'}), throwsA(isA<AssertionError>()));
    });

    test('what a release build shows can still be read', () {
      expect(L10n.fillPlaces('Ответ: {name}', const {}), 'Ответ: …');
      expect(L10n.fillPlaces('Назад', const {'name': 'а'}), 'Назад');
    });

    test('t still serves where a function of one string is asked for', () {
      final String Function(String) lookup = ru.t;
      expect(lookup('message_hint'), 'Сообщение...');
    });

    test('a key nobody has comes back as it is, from t and from pick', () {
      expect(ru.t('no.such_key'), 'no.such_key');
      expect(ru.pick(const {}, 'nothing'), 'nothing');
      expect(
        tg.pick(const {
          'demo.a': {'ru': 'Да {x}', 'tg': 'Ҳа {x}', 'en': 'Yes {x}'},
        }, 'demo.a', {'x': 1}),
        'Ҳа 1',
      );
    });

    test('a phone set to none of the three gets Russian', () {
      const other = L10n(Locale('de'));
      expect(other.language, 'ru');
      expect(other.t('kit.back'), 'Назад');
      expect(other.n('people.n.members', 2), '2 участника');
    });
  });

  test('every word of our own has its three languages', () {
    final keys = ownKeys.split(RegExp(r'\s+')).where((k) => k.isNotEmpty).toList();
    expect(keys, hasLength(46));
    for (final key in keys) {
      for (final l in all) {
        expect(l.t(key), isNot(key), reason: '$key in ${l.language}');
      }
    }
  });

  test('a word the prototype has is not written a second time', () {
    final taken = {
      for (final said in screenWords.values) (said['ru'], said['tg'], said['en']),
    };
    final own = [
      ...ownKeys.split(RegExp(r'\s+')).where((k) => k.isNotEmpty),
      // The name of a list in the phone's settings, which is not a screen.
      ...newKeys.keys.where((key) => key != 'app.push_channel' && newKeys[key]!.isEmpty),
    ];
    for (final key in own) {
      expect(taken, isNot(contains((ru.t(key), tg.t(key), en.t(key)))), reason: key);
    }
  });

  test('the keys of the seams are there, with their places', () {
    for (final MapEntry(key: key, value: places) in newKeys.entries) {
      for (final l in all) {
        final said = l.t(key, {for (final p in places) p: '<$p>'});
        expect(said, isNot(key));
        for (final p in places) {
          expect(said, contains('<$p>'), reason: '$key in ${l.language}');
        }
      }
    }
  });

  test('the question about a big file names no kind of network', () {
    for (final l in all) {
      expect(l.t('app.big_file', {'size': l.size(9000000)}),
          isNot(matches(RegExp('мобильн|интернет|mobile|data|Wi-Fi', caseSensitive: false))));
    }
  });

  test('a failed download does not speak of sending', () {
    expect(ru.t('app.file_failed'), isNot(contains('отправ')));
    expect(tg.t('app.file_failed'), isNot(contains('Фиристод')));
    expect(en.t('app.file_failed'), isNot(contains('send')));
  });

  test('t looks in the prototype words second', () {
    expect(screenWords.containsKey('kit.back'), isTrue);
    expect(tg.t('kit.back'), 'Бозгашт');
    expect(ru.t('conversations.sys_left', {'who': 'Мадина'}), 'Мадина выходит из группы');
  });

  test('a size of a file', () {
    expect(ru.size(0), '0\u00a0Б');
    expect(ru.size(1023), '1023\u00a0Б');
    expect(ru.size(1024), '1\u00a0КБ');
    expect(ru.size(245760), '240\u00a0КБ');
    expect(ru.size(3250586), '3,1\u00a0МБ');
    expect(tg.size(3250586), '3,1\u00a0МБ');
    expect(en.size(3250586), '3.1\u00a0MB');
    expect(en.size(5 * 1024 * 1024), '5\u00a0MB');
    expect(ru.size(1024 * 1024 - 1), '1\u00a0МБ');
    expect(ru.size(250 * 1024 * 1024), '250\u00a0МБ');
    expect(ru.size(1610612736), '1,5\u00a0ГБ');
    expect(en.size(-5), '0\u00a0B');
  });

  testWidgets('a Tajik phone gets Tajik from the framework, a Russian one Russian', (tester) async {
    late MaterialLocalizations material;
    late CupertinoLocalizations cupertino;
    late WidgetsLocalizations widgets;

    Future<void> show(String language) async {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(language),
        locale: Locale(language),
        supportedLocales: L10n.supportedLocales,
        localizationsDelegates: localizationDelegates,
        home: Builder(builder: (context) {
          material = MaterialLocalizations.of(context);
          cupertino = CupertinoLocalizations.of(context);
          widgets = WidgetsLocalizations.of(context);
          return const Scaffold(body: TextField());
        }),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await show('tg');
    expect(material.copyButtonLabel, 'Нусха бардоштан');
    expect(material.pasteButtonLabel, 'Гузоштан');
    expect(material.cutButtonLabel, 'Буридан');
    expect(material.selectAllButtonLabel, 'Ҳамаро интихоб кардан');
    expect(material.closeButtonLabel, 'Пӯшидан');
    expect(material.closeButtonTooltip, 'Пӯшидан');
    expect(material.backButtonTooltip, 'Бозгашт');
    expect(material.searchFieldLabel, 'Ҷустуҷӯ');
    expect(cupertino.copyButtonLabel, 'Нусха бардоштан');
    expect(cupertino.pasteButtonLabel, 'Гузоштан');
    expect(cupertino.cutButtonLabel, 'Буридан');
    expect(cupertino.selectAllButtonLabel, 'Ҳамаро интихоб кардан');
    expect(cupertino.backButtonLabel, 'Бозгашт');
    expect(cupertino.searchTextFieldPlaceholderLabel, 'Ҷустуҷӯ');
    expect(widgets.copyButtonLabel, 'Нусха бардоштан');
    // What has no Tajik of its own is Russian, not English.
    expect(material.viewLicensesButtonLabel, isNot(contains('licen')));
    expect(material.formatMonthYear(DateTime(2026, 12)), contains('2026'));

    await show('ru');
    expect(material.copyButtonLabel, 'Копировать');
    expect(cupertino.backButtonLabel, 'Назад');
  });
}
