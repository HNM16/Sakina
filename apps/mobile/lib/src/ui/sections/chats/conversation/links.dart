/// Web addresses in the words of a message.
///
/// Only what is surely one: it begins with http://, https:// or www., and the
/// name of the site after it is written the way a name of a site is. Anything
/// else stays words, because a link that leads somewhere else than it says is
/// worse than none.
library;

/// A web address in a text, from [start] to [end].
class FoundLink {
  const FoundLink({
    required this.start,
    required this.end,
    required this.address,
    required this.host,
    required this.hostEnd,
    required this.mixed,
    required this.program,
  });

  final int start;
  final int end;

  /// What the phone is asked to open.
  final Uri address;

  /// The site as a person reads it, in small letters.
  final String host;

  /// Where the name of the site ends in the text.
  final int hostEnd;

  /// The name has letters of more than one alphabet.
  final bool mixed;

  /// The address ends in the name of a program.
  final bool program;

  /// Asked about every time, not only the first.
  bool get asksAlways => mixed || program;

  @override
  String toString() => 'FoundLink($start, $end, $host)';
}

/// The addresses in [text], from the first to the last.
List<FoundLink> findLinks(String text) {
  // Almost no message has one, and all of them are asked.
  if (!text.contains('.')) return const [];
  final found = <FoundLink>[];
  for (final start in _starts.allMatches(text)) {
    if (found.isNotEmpty && start.start < found.last.end) continue;
    final link = _read(text, start);
    if (link != null) found.add(link);
  }
  return found;
}

/// How a long address is shown: the name of the site whole, and what comes after
/// it cut at the end. [address] is the text of the link, [nameEnd] where the
/// name of the site ends in it.
String shortAddress(String address, int nameEnd, {int most = 64}) {
  if (address.length <= most) return address;
  final kept = nameEnd > most - 1 ? nameEnd : most - 1;
  if (kept >= address.length) return address;
  // Not through the middle of a letter that is written with two numbers.
  final half = address.codeUnitAt(kept - 1);
  return '${address.substring(0, half >= 0xD800 && half < 0xDC00 ? kept - 1 : kept)}…';
}

/// Where one can begin: not inside a word, a mail address or another address.
final _starts = RegExp(
  r'(?<![\p{L}\p{M}\p{N}@._/\\:%&=+~#$-])(https?://|www\.)',
  caseSensitive: false,
  unicode: true,
);

/// All of it up to a space or a sign that never stands in an address.
final _whole = RegExp(r'[^\s<>"«»“”„‘’`{}|^]*', unicode: true);

/// One part of the name of a site, between two dots.
final _part = RegExp(r'^[\p{L}\p{M}\p{N}]([\p{L}\p{M}\p{N}-]*[\p{L}\p{M}\p{N}])?$', unicode: true);

/// The last part is letters, never a number: 192.168.0.1 and 12.05.2026 are none.
final _last = RegExp(r'^(\p{L}[\p{L}\p{M}]+|xn--[a-z0-9-]*[a-z0-9])$', unicode: true);

/// What is not seen, or turns the letters after it round.
final _unseen = RegExp(
  '[\u0000-\u0008\u000E-\u001F\u007F-\u009F\u00AD\u034F\u061C\u115F\u1160\u17B4\u17B5'
  '\u180B-\u180F\u200B-\u200F\u202A-\u202E\u2060-\u206F\u3164\uFE00-\uFE0F\uFEFF\uFFA0\uFFF0-\uFFFC]',
);

final _name = RegExp(r'^[^/?#:]+', unicode: true);
final _port = RegExp(r'^:([0-9]{1,5})(?=[/?#]|$)');

const _closing = {')': '(', ']': '['};
const _afterwards = '.,;:!?…\'*';

FoundLink? _read(String text, RegExpMatch start) {
  var whole = _whole.matchAsPrefix(text, start.start)!.group(0)!;
  whole = _withoutEnd(whole);
  final opening = start.group(1)!;
  final www = opening.toLowerCase() == 'www.';
  final at = www ? 0 : opening.length;
  if (whole.length <= opening.length) return null;
  if (_unseen.hasMatch(whole) || whole.contains(r'\')) return null;

  final name = _name.firstMatch(whole.substring(at))?.group(0);
  if (name == null) return null;
  final site = _site(name);
  if (site == null || www && site.parts.length < 3) return null;

  var rest = whole.substring(at + name.length);
  final port = _port.firstMatch(rest);
  if (port != null) {
    final number = int.parse(port.group(1)!);
    if (number < 1 || number > 65535) return null;
  } else if (rest.startsWith(':')) {
    return null;
  }
  // Http, so that a site that has nothing else opens too: one that has more
  // turns it over by itself.
  final scheme = www ? 'http://' : opening.toLowerCase();
  if (rest.contains('%') && _brokenPercent.hasMatch(rest)) {
    rest = rest.replaceAllMapped(_brokenPercent, (_) => '%25');
  }
  final address = Uri.tryParse('$scheme${site.ascii}$rest');
  if (address == null || address.host != site.ascii || address.userInfo.isNotEmpty) {
    return null;
  }
  return FoundLink(
    start: start.start,
    end: start.start + whole.length,
    address: address,
    host: site.shown,
    hostEnd: start.start + at + name.length,
    // The www. before a name is not part of anybody's.
    mixed: _mixed(site.shown.replaceFirst(_www, '')),
    program: _isProgram(address),
  );
}

final _www = RegExp(r'^www\.');

final _brokenPercent = RegExp(r'%(?![0-9A-Fa-f]{2})');

/// Without the signs of the sentence it stands in. A bracket is left on when it
/// was opened inside the address.
String _withoutEnd(String address) {
  var end = address.length;
  while (end > 0) {
    final last = address[end - 1];
    if (_afterwards.contains(last)) {
      end--;
      continue;
    }
    final opened = _closing[last];
    if (opened == null) break;
    final before = address.substring(0, end);
    if (opened.allMatches(before).length >= last.allMatches(before).length) break;
    end--;
  }
  return address.substring(0, end);
}

/// The name of a site, or null when it is not surely one.
({List<String> parts, String shown, String ascii})? _site(String name) {
  final parts = name.toLowerCase().split('.');
  if (parts.length < 2) return null;
  final shown = <String>[], ascii = <String>[];
  for (final part in parts) {
    if (!_part.hasMatch(part)) return null;
    if (part.startsWith('xn--')) {
      // Written in the letters of the network. A person is shown what it stands
      // for.
      final letters = punycodeDecode(part.substring(4));
      if (letters == null || !_part.hasMatch(letters)) return null;
      shown.add(letters);
      ascii.add(part);
    } else {
      final plain = part.codeUnits.every((c) => c < 0x80);
      final written = plain ? part : 'xn--${punycodeEncode(part)}';
      shown.add(part);
      ascii.add(written);
    }
    if (ascii.last.length > 63) return null;
  }
  // Words written on to the end of an address are not part of a site's name.
  if (!_last.hasMatch(parts.last) || _mixed(shown.last)) return null;
  final all = ascii.join('.');
  if (all.length > 253) return null;
  return (parts: parts, shown: shown.join('.'), ascii: all);
}

/// Letters of more than one alphabet in [name]. Digits and lines belong to all.
bool _mixed(String name) {
  int? seen;
  for (final rune in name.runes) {
    final own = _alphabet(rune);
    if (own == 0) continue;
    if (seen != null && seen != own) return true;
    seen = own;
  }
  return false;
}

/// 0 is none in particular: a digit, a dot, a line.
int _alphabet(int rune) => switch (rune) {
      < 0x41 => 0,
      <= 0x5A || >= 0x61 && <= 0x7A => 1,
      < 0xAA => 0,
      <= 0x024F || >= 0x1E00 && <= 0x1EFF || >= 0xFF21 && <= 0xFF5A => 1,
      >= 0x0300 && <= 0x036F => 0,
      >= 0x0370 && <= 0x03FF || >= 0x1F00 && <= 0x1FFF => 2,
      >= 0x0400 && <= 0x052F || >= 0x1C80 && <= 0x1C8F || >= 0x2DE0 && <= 0x2DFF => 3,
      >= 0xA640 && <= 0xA69F => 3,
      >= 0x0530 && <= 0x058F => 4,
      >= 0x0590 && <= 0x05FF => 5,
      >= 0x0600 && <= 0x077F || >= 0x08A0 && <= 0x08FF => 6,
      >= 0xFB50 && <= 0xFDFF || >= 0xFE70 && <= 0xFEFE => 6,
      _ => 7,
    };

const _programs = {
  'apk', 'apks', 'apkm', 'xapk', 'aab', 'ipa', 'mobileconfig', //
  'exe', 'msi', 'msix', 'appx', 'bat', 'cmd', 'scr', 'pif', 'com', 'ps1',
  'vbs', 'vbe', 'jse', 'wsf', 'hta', 'lnk', 'reg', 'jar',
  'dmg', 'pkg', 'app', 'command', 'deb', 'rpm', 'run', 'sh', 'appimage',
};

/// The name at the end of the address, or of what is asked of it, is a program's.
bool _isProgram(Uri address) {
  bool isOne(String what) {
    var name = what;
    try {
      name = Uri.decodeComponent(what);
    } on Object {
      // Not letters: the name is read as it stands.
    }
    name = name.trim().toLowerCase();
    while (name.endsWith('/') || name.endsWith('.')) {
      name = name.substring(0, name.length - 1);
    }
    final dot = name.lastIndexOf('.');
    return dot > 0 && _programs.contains(name.substring(dot + 1));
  }

  if (isOne(address.path)) return true;
  if (!address.hasQuery) return false;
  return address.query.split('&').any((asked) {
    final value = asked.substring(asked.indexOf('=') + 1);
    // An address given on to another page ends in the name of a site.
    return isOne(value) && !value.toLowerCase().endsWith('.com');
  });
}

// ------------------------------------------- the letters of the network, RFC 3492

const _base = 36, _tMin = 1, _tMax = 26, _skew = 38, _damp = 700;

int _adapt(int delta, int points, {required bool first}) {
  var rest = first ? delta ~/ _damp : delta ~/ 2;
  rest += rest ~/ points;
  var k = 0;
  while (rest > (_base - _tMin) * _tMax ~/ 2) {
    rest ~/= _base - _tMin;
    k += _base;
  }
  return k + (_base - _tMin + 1) * rest ~/ (rest + _skew);
}

int _threshold(int k, int bias) => k <= bias ? _tMin : (k >= bias + _tMax ? _tMax : k - bias);

String _digit(int value) => String.fromCharCode(value < 26 ? value + 0x61 : value - 26 + 0x30);

/// One part of a name in Latin letters, without the `xn--` before it.
String punycodeEncode(String part) {
  final runes = part.runes.toList();
  final out = StringBuffer();
  final plain = [for (final r in runes) if (r < 0x80) r];
  plain.forEach(out.writeCharCode);
  if (plain.isNotEmpty) out.write('-');
  var n = 0x80, delta = 0, bias = 72, done = plain.length;
  while (done < runes.length) {
    final next = runes.where((r) => r >= n).reduce((a, b) => a < b ? a : b);
    delta += (next - n) * (done + 1);
    n = next;
    for (final rune in runes) {
      if (rune < n) delta++;
      if (rune != n) continue;
      var q = delta;
      for (var k = _base;; k += _base) {
        final t = _threshold(k, bias);
        if (q < t) break;
        out.write(_digit(t + (q - t) % (_base - t)));
        q = (q - t) ~/ (_base - t);
      }
      out.write(_digit(q));
      bias = _adapt(delta, done + 1, first: done == plain.length);
      delta = 0;
      done++;
    }
    delta++;
    n++;
  }
  return out.toString();
}

/// The other way. Null for what is not written so.
String? punycodeDecode(String written) {
  final line = written.lastIndexOf('-');
  final out = <int>[if (line > 0) ...written.substring(0, line).codeUnits];
  if (out.any((c) => c >= 0x80)) return null;
  var n = 0x80, i = 0, bias = 72, at = line > 0 ? line + 1 : 0;
  while (at < written.length) {
    final before = i;
    var weight = 1;
    for (var k = _base;; k += _base) {
      if (at >= written.length) return null;
      final c = written.codeUnitAt(at++);
      final digit = switch (c) {
        >= 0x61 && <= 0x7A => c - 0x61,
        >= 0x30 && <= 0x39 => c - 0x30 + 26,
        _ => -1,
      };
      if (digit < 0) return null;
      i += digit * weight;
      if (i > 0x7FFFFFFF) return null;
      final t = _threshold(k, bias);
      if (digit < t) break;
      weight *= _base - t;
      if (weight > 0x7FFFFFFF) return null;
    }
    final points = out.length + 1;
    bias = _adapt(i - before, points, first: before == 0);
    n += i ~/ points;
    i %= points;
    if (n > 0x10FFFF || n >= 0xD800 && n < 0xE000) return null;
    out.insert(i++, n);
  }
  return out.isEmpty ? null : String.fromCharCodes(out);
}
