import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/sections/chats/conversation/links.dart';

/// The text, what of it is a link, and the site.
typedef _Case = ({String text, String? link, String? site});

_Case _is(String text, String link, String site) => (text: text, link: link, site: site);
_Case _none(String text) => (text: text, link: null, site: null);

final _table = <_Case>[
  // Plain ones.
  _is('https://example.com', 'https://example.com', 'example.com'),
  _is('http://example.com', 'http://example.com', 'example.com'),
  _is('www.example.com', 'www.example.com', 'www.example.com'),
  _is('HTTPS://Example.COM/Путь', 'HTTPS://Example.COM/Путь', 'example.com'),
  _is('https://maps.example.com/@38.55,68.78,15z', 'https://maps.example.com/@38.55,68.78,15z', 'maps.example.com'),
  _is('https://a.b.c.example.org/x', 'https://a.b.c.example.org/x', 'a.b.c.example.org'),
  _is('https://example.com:8080/x', 'https://example.com:8080/x', 'example.com'),
  _is('https://example.com?a=1&b=2', 'https://example.com?a=1&b=2', 'example.com'),
  _is('https://example.com#part', 'https://example.com#part', 'example.com'),
  _is('https://x-y.example.tj/a_b-c', 'https://x-y.example.tj/a_b-c', 'x-y.example.tj'),
  _is('https://2gis.tj/dushanbe', 'https://2gis.tj/dushanbe', '2gis.tj'),
  _is('https://example.museum', 'https://example.museum', 'example.museum'),

  // In a sentence, in three languages.
  _is('Смотри https://example.com вечером', 'https://example.com', 'example.com'),
  _is('Инро бин: https://example.tj/хабар', 'https://example.tj/хабар', 'example.tj'),
  _is('Look at www.example.com, please', 'www.example.com', 'www.example.com'),
  _is('Вот.\nhttps://example.com\nКрасиво?', 'https://example.com', 'example.com'),

  // A sign of the sentence at the end.
  _is('Это https://example.com.', 'https://example.com', 'example.com'),
  _is('Это https://example.com/a.', 'https://example.com/a', 'example.com'),
  _is('Видел https://example.com?', 'https://example.com', 'example.com'),
  _is('Видел https://example.com/a?!', 'https://example.com/a', 'example.com'),
  _is('https://example.com/a...', 'https://example.com/a', 'example.com'),
  _is('https://example.com/a…', 'https://example.com/a', 'example.com'),
  _is('https://example.com, потом домой', 'https://example.com', 'example.com'),
  _is('https://example.com; и ещё', 'https://example.com', 'example.com'),
  _is('https://example.com: вот', 'https://example.com', 'example.com'),
  _is('*https://example.com*', 'https://example.com', 'example.com'),
  _is('«https://example.com»', 'https://example.com', 'example.com'),
  _is('"https://example.com/a"', 'https://example.com/a', 'example.com'),
  _is('„https://example.com“', 'https://example.com', 'example.com'),
  _is("'https://example.com/a'", 'https://example.com/a', 'example.com'),
  _is('<https://example.com/a>', 'https://example.com/a', 'example.com'),
  _is('https://example.com/', 'https://example.com/', 'example.com'),
  _is('https://example.com/a/b/', 'https://example.com/a/b/', 'example.com'),

  // Brackets.
  _is('(https://example.com)', 'https://example.com', 'example.com'),
  _is('(см. https://example.com/a).', 'https://example.com/a', 'example.com'),
  _is('[https://example.com/a]', 'https://example.com/a', 'example.com'),
  _is('https://example.org/wiki/Памир_(горы)', 'https://example.org/wiki/Памир_(горы)', 'example.org'),
  _is('(https://example.org/wiki/Памир_(горы))', 'https://example.org/wiki/Памир_(горы)', 'example.org'),
  _is('https://example.org/a[1]', 'https://example.org/a[1]', 'example.org'),

  // Sites in Cyrillic, Russian and Tajik.
  _is('https://пример.рф', 'https://пример.рф', 'пример.рф'),
  _is('https://почта.пример.рф/вход', 'https://почта.пример.рф/вход', 'почта.пример.рф'),
  _is('www.пример.рф', 'www.пример.рф', 'www.пример.рф'),
  _is('Ба https://ҷавоб-ғизо.рф дароед', 'https://ҷавоб-ғизо.рф', 'ҷавоб-ғизо.рф'),
  _is('https://ӯқӣ.рф.', 'https://ӯқӣ.рф', 'ӯқӣ.рф'),
  _is('https://xn--e1afmkfd.xn--p1ai/a', 'https://xn--e1afmkfd.xn--p1ai/a', 'пример.рф'),
  _is('https://müller.example', 'https://müller.example', 'müller.example'),

  // Never when unsure: no beginning that says it is one.
  _none('example.com'),
  _none('пример.рф'),
  _none('Приехал.Потом позвоню'),
  _none('ftp://example.com/file'),
  _none('javascript:alert(1)'),
  _none('mailto:ali@example.com'),
  _none('tel:+992900000000'),
  _none('sakina://chat/1'),

  // Mail addresses.
  _none('ali@example.com'),
  _none('Пиши на ali.v@www.example.com'),
  _none('ali@https://example.com'),
  _none('https://ali@example.com'),
  _none('https://example.com@example.org/a'),
  _none('https://example.com:pass@example.org'),

  // Names that are not names of a site.
  _none('https://example..com'),
  _none('https://.example.com'),
  _none('https://example'),
  _none('https://localhost/a'),
  _none('https://'),
  _none('www.'),
  _none('www.example'),
  _none('www..com'),
  _none('https://-example.com'),
  _none('https://example-.com'),
  _none('https://exa_mple.com'),
  _none('https://example.com:99999/a'),
  _none('https://example.com:80a/a'),
  _none(r'https://example.com\@example.org'),
  _none('https://exam\u200Bple.com'),
  _none('https://example.com/\u202Egpj.exe'),
  _none('https://exa\u00ADmple.com/a'),
  _none('https://xn--.com'),
  _none('https://${'a' * 64}.com'),
  _none('https://example.c'),
  _none('https://example.comпривет'),
  _none('Вот www.example.comхабар'),
  _none('https://example.com%2F@example.org'),

  // Numbers with dots.
  _none('http://192.168.0.1'),
  _none('https://12.05.2026'),
  _none('www.12.05'),
  _none('12.05.2026'),
  _none('Курс 10.94, потом 10.95'),
  _none('v1.2.3'),
  _is('https://12.05.example.com', 'https://12.05.example.com', '12.05.example.com'),

  // Inside another word it is not one.
  _none('xhttps://example.com'),
  _none('яwww.example.com'),
  _none('/www.example.com'),
  _none('_www.example.com_'),
];

void main() {
  test('the table is long enough to mean something', () {
    expect(_table.length, greaterThanOrEqualTo(60));
  });

  for (final c in _table) {
    test('${c.link == null ? 'words' : 'a link'}: ${c.text.replaceAll('\n', ' ')}', () {
      final found = findLinks(c.text);
      expect([for (final l in found) c.text.substring(l.start, l.end)], [if (c.link != null) c.link]);
      expect([for (final l in found) l.host], [if (c.site != null) c.site]);
    });
  }

  test('several in one message, each its own', () {
    const text = 'Сначала https://a.example.com/1, потом www.b.example.com (или https://в.рф).';
    expect(
      [for (final l in findLinks(text)) text.substring(l.start, l.end)],
      ['https://a.example.com/1', 'www.b.example.com', 'https://в.рф'],
    );
  });

  test('an address inside another is part of it', () {
    const text = 'https://example.com/?to=https://example.org/a';
    expect(findLinks(text), hasLength(1));
    expect(findLinks(text).single.host, 'example.com');
  });

  test('the phone is given the letters of the network, and the person the real name', () {
    final link = findLinks('https://Пример.рф/вход?a=б').single;
    expect(link.host, 'пример.рф');
    expect(link.address.host, 'xn--e1afmkfd.xn--p1ai');
    expect(link.address.scheme, 'https');
    expect('${link.address}', 'https://xn--e1afmkfd.xn--p1ai/%D0%B2%D1%85%D0%BE%D0%B4?a=%D0%B1');
    expect('${findLinks('www.example.com/a').single.address}', 'http://www.example.com/a');
    expect('${findLinks('https://example.com/100%').single.address}', 'https://example.com/100%25');
  });

  test('letters of two alphabets are seen', () {
    bool mixed(String text) => findLinks(text).single.mixed;
    expect(mixed('https://example.com'), isFalse);
    expect(mixed('https://пример.рф'), isFalse);
    expect(mixed('https://ҷавоб.рф'), isFalse);
    expect(mixed('https://2gis-1.tj'), isFalse);
    expect(mixed('https://exаmple.com'), isTrue, reason: 'one letter is Cyrillic');
    expect(mixed('https://пример.com'), isTrue);
    expect(mixed('https://www.пример.рф'), isFalse);
    expect(mixed('www.примеr.рф'), isTrue);
    expect(mixed('https://ехаmрlе.com'), isTrue);
    expect(mixed('https://gοοgle.example'), isTrue, reason: 'two are Greek');
    expect(mixed('https://xn--e1afmkfd.com'), isTrue, reason: 'what it stands for is Cyrillic');
    expect(mixed('https://xn--e1afmkfd.xn--p1ai'), isFalse);
  });

  test('a program is seen by the end of the address', () {
    bool program(String text) => findLinks(text).single.program;
    for (final yes in [
      'https://example.com/sakina.apk',
      'https://example.com/a/b/Setup.EXE',
      'https://example.com/app.ipa',
      'https://example.com/x.msi?from=chat',
      'https://example.com/x.apk#a',
      'https://example.com/x%2Eapk',
      'https://example.com/get?file=x.apk',
      'https://example.com/x.apk/',
      'https://example.com/x.xapk',
    ]) {
      expect(program(yes), isTrue, reason: yes);
    }
    for (final no in [
      'https://example.com',
      'https://example.com/apk',
      'https://example.com/photo.jpg',
      'https://example.com/x.apk.html',
      'https://example.com/go?to=https://example.org.com',
      'https://exe.example.com/a.pdf',
    ]) {
      expect(program(no), isFalse, reason: no);
    }
  });

  test('a long address is cut behind the name of the site, never in it', () {
    final site = '${'site' * 20}.example.com';
    final long = 'https://example.com/${'a' * 200}';
    expect(shortAddress('https://example.com/a', 19), 'https://example.com/a');
    expect(shortAddress(long, 19), 'https://example.com/${'a' * 43}…');
    expect(shortAddress('https://$site/${'b' * 40}', 8 + site.length), 'https://$site…');
    expect(shortAddress('https://$site', 8 + site.length), 'https://$site');
  });

  group('the letters of the network', () {
    for (final (letters, written) in [
      ('пример', 'e1afmkfd'),
      ('рф', 'p1ai'),
      ('испытание', '80akhbyknj4f'),
      ('bücher', 'bcher-kva'),
      ('müller', 'mller-kva'),
      ('他们为什么不说中文', 'ihqwcrb4cv8a8dqg056pqjye'),
    ]) {
      test(letters, () {
        expect(punycodeEncode(letters), written);
        expect(punycodeDecode(written), letters);
      });
    }

    test('what is not written so is refused', () {
      expect(punycodeDecode('!!'), isNull);
      expect(punycodeDecode('99999999999999'), isNull);
      expect(punycodeDecode(''), isNull);
    });
  });
}
