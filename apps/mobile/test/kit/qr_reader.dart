import 'dart:convert';

/// Reads a QR code of versions 1 to 6 and level M, for the tests only.
///
/// It is written from the standard and shares nothing with the code it checks.
/// It corrects no errors: a module that is wrong is an error here.
String readQr(List<List<bool>> modules) {
  final side = modules.length;
  final version = (side - 17) ~/ 4;
  if (side != 17 + version * 4 || version < 1 || version > 6) {
    throw FormatException('$side modules are no code of ours');
  }
  for (final row in modules) {
    if (row.length != side) throw const FormatException('not a square');
  }

  // The format stands twice: beside the first corner, and beside the others.
  int bits(Iterable<bool> of) =>
      of.fold(0, (sum, on) => sum << 1 | (on ? 1 : 0));
  final first = bits([
    for (final c in [0, 1, 2, 3, 4, 5, 7, 8]) modules[8][c],
    for (final r in [7, 5, 4, 3, 2, 1, 0]) modules[r][8],
  ]);
  final second = bits([
    for (var i = 0; i < 7; i++) modules[side - 1 - i][8],
    for (var i = 7; i >= 0; i--) modules[8][side - 1 - i],
  ]);
  if (first != second) throw const FormatException('the two formats differ');
  if (!modules[side - 8][8]) throw const FormatException('no dark module');
  final format = first ^ 0x5412;
  var rest = format;
  for (var i = 14; i >= 10; i--) {
    if (rest >> i & 1 == 1) rest ^= 0x537 << (i - 10);
  }
  if (rest != 0) throw const FormatException('the format is damaged');
  if (format >> 13 != 0) throw const FormatException('not level M');
  final mask = format >> 10 & 7;

  bool isFrame(int r, int c) {
    if (r == 6 || c == 6) return true;
    if (r < 9 && c < 9) return true;
    if (r < 9 && c >= side - 8 || c < 9 && r >= side - 8) return true;
    final middle = side - 7;
    return version > 1 && (r - middle).abs() <= 2 && (c - middle).abs() <= 2;
  }

  for (var i = 8; i < side - 8; i++) {
    if (modules[6][i] != i.isEven || modules[i][6] != i.isEven) {
      throw const FormatException('the timing line is damaged');
    }
  }

  bool turned(int r, int c) => switch (mask) {
        0 => (r + c) % 2 == 0,
        1 => r % 2 == 0,
        2 => c % 3 == 0,
        3 => (r + c) % 3 == 0,
        4 => (r ~/ 2 + c ~/ 3) % 2 == 0,
        5 => (r * c) % 2 + (r * c) % 3 == 0,
        6 => ((r * c) % 2 + (r * c) % 3) % 2 == 0,
        _ => ((r + c) % 2 + (r * c) % 3) % 2 == 0,
      };

  final stream = <bool>[];
  var up = true;
  for (var right = side - 1; right > 0; right -= 2) {
    if (right == 6) right--;
    for (var i = 0; i < side; i++) {
      final r = up ? side - 1 - i : i;
      for (final c in [right, right - 1]) {
        if (!isFrame(r, c)) stream.add(modules[r][c] != turned(r, c));
      }
    }
    up = !up;
  }
  final words = [
    for (var i = 0; i + 8 <= stream.length; i += 8)
      bits(stream.sublist(i, i + 8)),
  ];

  // Blocks, data words in one, correction words in one: table 9, level M.
  final (blocks, data, fix) = const [
    (1, 16, 10),
    (1, 28, 16),
    (1, 44, 26),
    (2, 32, 18),
    (2, 43, 24),
    (4, 27, 16),
  ][version - 1];
  final parts = [for (var i = 0; i < blocks; i++) <int>[]];
  for (var i = 0; i < blocks * (data + fix); i++) {
    parts[i % blocks].add(words[i]);
  }
  for (final part in parts) {
    _isWhole(part, fix);
  }

  final read = [for (final part in parts) ...part.take(data)];
  final all = [
    for (final word in read)
      for (var i = 7; i >= 0; i--) word >> i & 1 == 1,
  ];
  if (bits(all.take(4)) != 4) throw const FormatException('not byte mode');
  final length = bits(all.sublist(4, 12));
  return utf8.decode([
    for (var i = 0; i < length; i++) bits(all.sublist(12 + i * 8, 20 + i * 8)),
  ]);
}

/// A block is whole when it is nothing at each of the powers it was made from.
void _isWhole(List<int> block, int fix) {
  int times(int a, int b) {
    var sum = 0;
    for (var i = 0; i < 8; i++) {
      if (b >> i & 1 == 1) sum ^= a << i;
    }
    for (var i = 14; i >= 8; i--) {
      if (sum >> i & 1 == 1) sum ^= 0x11d << (i - 8);
    }
    return sum;
  }

  var power = 1;
  for (var i = 0; i < fix; i++) {
    var value = 0;
    for (final word in block) {
      value = times(value, power) ^ word;
    }
    if (value != 0) throw const FormatException('a word is damaged');
    power = times(power, 2);
  }
}
