import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme.dart';

/// The modules of the QR code for [text], row by row; true is a dark one.
///
/// ISO/IEC 18004: byte mode, correction level M, the smallest of versions 1 to
/// 6 that holds the text, and the mask with the least penalty. That is up to
/// 106 bytes, several times the longest thing this app puts in a code.
///
/// Throws an [ArgumentError] for more than that.
List<List<bool>> qrModules(String text) {
  final bytes = utf8.encode(text);
  // 4 bits say what kind of data follows and 8 how much of it.
  final needed = 12 + bytes.length * 8;
  final version = _Version.all.indexWhere((v) => needed <= v.data * 8);
  if (version < 0) {
    throw ArgumentError.value(text, 'text', 'longer than a code of ours holds');
  }
  return _Matrix(version + 1, _Version.all[version].codewords(bytes)).best();
}

/// How many codewords a version has, and how they are cut into blocks.
class _Version {
  const _Version(this.fix, this.blocks, this.block);

  /// Correction codewords for each block, how many blocks, and the data
  /// codewords in one.
  final int fix;
  final int blocks;
  final int block;

  int get data => blocks * block;

  static const all = [
    _Version(10, 1, 16),
    _Version(16, 1, 28),
    _Version(26, 1, 44),
    _Version(18, 2, 32),
    _Version(24, 2, 43),
    _Version(16, 4, 27),
  ];

  /// Everything that is written into the code, in the order it is written.
  Uint8List codewords(List<int> bytes) {
    final bits = <int>[];
    void put(int value, int count) {
      for (var i = count - 1; i >= 0; i -= 1) {
        bits.add(value >> i & 1);
      }
    }

    put(4, 4);
    put(bytes.length, 8);
    for (final byte in bytes) {
      put(byte, 8);
    }
    put(0, (data * 8 - bits.length).clamp(0, 4));
    while (bits.length % 8 != 0) {
      bits.add(0);
    }

    final words = Uint8List(data);
    for (var i = 0; i < bits.length; i += 1) {
      words[i >> 3] |= bits[i] << (7 - (i & 7));
    }
    for (var i = bits.length ~/ 8, pad = 0; i < data; i += 1, pad += 1) {
      words[i] = pad.isEven ? 0xec : 0x11;
    }

    final own = [
      for (var i = 0; i < blocks; i += 1)
        Uint8List.sublistView(words, i * block, (i + 1) * block),
    ];
    final fixes = [for (final part in own) _Field.correction(part, fix)];
    return Uint8List.fromList([
      for (var i = 0; i < block; i += 1)
        for (final part in own) part[i],
      for (var i = 0; i < fix; i += 1)
        for (final part in fixes) part[i],
    ]);
  }
}

/// GF(256) with the polynomial of QR codes, 0x11D.
abstract final class _Field {
  static final _exp = Uint8List(512);
  static final _log = () {
    final log = Uint8List(256);
    for (var i = 0, x = 1; i < 255; i += 1) {
      _exp[i] = _exp[i + 255] = x;
      log[x] = i;
      x <<= 1;
      if (x & 256 != 0) x ^= 0x11d;
    }
    return log;
  }();

  static int _times(int a, int b) =>
      a == 0 || b == 0 ? 0 : _exp[_log[a] + _log[b]];

  static List<int> correction(List<int> data, int count) {
    // Fills both tables before the powers are read.
    _log;
    var generator = [1];
    for (var i = 0; i < count; i += 1) {
      final next = List.filled(generator.length + 1, 0);
      for (final (at, factor) in generator.indexed) {
        next[at] ^= factor;
        next[at + 1] ^= _times(factor, _exp[i]);
      }
      generator = next;
    }
    final rest = [...data, ...List.filled(count, 0)];
    for (var i = 0; i < data.length; i += 1) {
      final lead = rest[i];
      if (lead == 0) continue;
      for (var j = 1; j < generator.length; j += 1) {
        rest[i + j] ^= _times(generator[j], lead);
      }
    }
    return rest.sublist(data.length);
  }
}

typedef _Grid = List<List<bool>>;

class _Matrix {
  _Matrix(this.version, this.words) : side = 17 + 4 * version;

  final int version;
  final Uint8List words;
  final int side;

  /// Where the middle of the small square stands, besides row and column 6.
  static const _align = [0, 18, 22, 26, 30, 34];

  static final _masks = <bool Function(int r, int c)>[
    (r, c) => (r + c).isEven,
    (r, c) => r.isEven,
    (r, c) => c % 3 == 0,
    (r, c) => (r + c) % 3 == 0,
    (r, c) => (r ~/ 2 + c ~/ 3).isEven,
    (r, c) => r * c % 2 + r * c % 3 == 0,
    (r, c) => (r * c % 2 + r * c % 3).isEven,
    (r, c) => ((r + c) % 2 + r * c % 3).isEven,
  ];

  _Grid best() {
    // null where the data goes.
    final base = List.generate(side, (_) => List<bool?>.filled(side, null));
    _frame(base);
    final free = [
      for (final row in base) [for (final module in row) module == null],
    ];
    _write(base);

    _Grid? chosen;
    var least = 1 << 30;
    for (var mask = 0; mask < _masks.length; mask += 1) {
      final grid = List.generate(
        side,
        (r) => List.generate(
          side,
          (c) => base[r][c]! ^ (free[r][c] && _masks[mask](r, c)),
        ),
      );
      _format(grid, mask);
      final penalty = _penalty(grid);
      if (penalty < least) {
        least = penalty;
        chosen = grid;
      }
    }
    return chosen!;
  }

  void _frame(List<List<bool?>> grid) {
    void corner(int top, int left) {
      for (var i = -1; i <= 7; i += 1) {
        for (var j = -1; j <= 7; j += 1) {
          final r = top + i, c = left + j;
          if (r < 0 || c < 0 || r >= side || c >= side) continue;
          final ring =
              (i - 3).abs() > (j - 3).abs() ? (i - 3).abs() : (j - 3).abs();
          grid[r][c] = ring != 2 && ring < 4;
        }
      }
    }

    corner(0, 0);
    corner(0, side - 7);
    corner(side - 7, 0);
    if (version > 1) {
      final middle = _align[version - 1];
      for (var i = -2; i <= 2; i += 1) {
        for (var j = -2; j <= 2; j += 1) {
          grid[middle + i][middle + j] =
              i.abs() == 2 || j.abs() == 2 || (i == 0 && j == 0);
        }
      }
    }
    for (var i = 8; i < side - 8; i += 1) {
      grid[6][i] = grid[i][6] = i.isEven;
    }
    // Room for the format, which is written with each mask.
    for (var i = 0; i < 9; i += 1) {
      grid[8][i] ??= false;
      grid[i][8] ??= false;
    }
    for (var i = 1; i <= 8; i += 1) {
      grid[8][side - i] ??= false;
      grid[side - i][8] ??= false;
    }
    grid[side - 8][8] = true;
  }

  /// Two columns at a time, from the right, up and down by turns.
  void _write(List<List<bool?>> grid) {
    var at = 0;
    for (var right = side - 1; right > 0; right -= 2) {
      if (right == 6) right = 5; // The column of the timing line.
      final up = ((side - 1 - right) >> 1).isEven;
      for (var i = 0; i < side; i += 1) {
        final r = up ? side - 1 - i : i;
        for (final c in [right, right - 1]) {
          if (grid[r][c] != null) continue;
          grid[r][c] = at < words.length * 8 &&
              words[at >> 3] >> (7 - (at & 7)) & 1 == 1;
          at += 1;
        }
      }
    }
  }

  /// Which mask it is, and that the level is M, twice.
  void _format(_Grid grid, int mask) {
    var rest = mask << 10;
    for (var i = rest.bitLength; i > 10; i = rest.bitLength) {
      rest ^= 0x537 << (i - 11);
    }
    final format = (mask << 10 | rest) ^ 0x5412;
    for (var i = 0; i < 15; i += 1) {
      final on = format >> i & 1 == 1;
      if (i < 6) {
        grid[i][8] = on;
      } else if (i < 8) {
        grid[i + 1][8] = on;
      } else if (i == 8) {
        grid[8][7] = on;
      } else {
        grid[8][14 - i] = on;
      }
      if (i < 8) {
        grid[8][side - 1 - i] = on;
      } else {
        grid[side - 15 + i][8] = on;
      }
    }
  }

  /// The four rules by which a mask is judged: long runs, squares, what looks
  /// like a corner, and more of one colour than of the other.
  int _penalty(_Grid grid) {
    var sum = 0;
    var dark = 0;
    for (var line = 0; line < side; line += 1) {
      for (final across in [true, false]) {
        bool at(int i) => across ? grid[line][i] : grid[i][line];
        var run = 1;
        for (var i = 1; i <= side; i += 1) {
          if (i < side && at(i) == at(i - 1)) {
            run += 1;
          } else {
            if (run >= 5) sum += run - 2;
            run = 1;
          }
        }
        var last = 0;
        for (var i = 0; i < side; i += 1) {
          last = (last << 1 | (at(i) ? 1 : 0)) & 0x7ff;
          if (i >= 10 && (last == 0x5d0 || last == 0x05d)) sum += 40;
        }
      }
    }
    for (var r = 0; r < side; r += 1) {
      for (var c = 0; c < side; c += 1) {
        final module = grid[r][c];
        if (module) dark += 1;
        if (r > 0 &&
            c > 0 &&
            module == grid[r - 1][c] &&
            module == grid[r][c - 1] &&
            module == grid[r - 1][c - 1]) {
          sum += 3;
        }
      }
    }
    final off = (dark * 20 / (side * side) - 10).abs().floor();
    return sum + off * 10;
  }
}

/// A QR code on its own white plate.
///
/// Black on white by day and by night: many cheap cameras do not read a light
/// code on a dark ground. Four empty modules stand round it, as a camera needs,
/// every module is so many whole pixels of the phone, and nothing lies over it.
class SakinaQr extends StatefulWidget {
  const SakinaQr({
    super.key,
    required this.text,
    required this.label,
    this.size = 288,
  });

  final String text;

  /// What a screen reader says: whose code it is.
  final String label;

  /// The plate from edge to edge, where there is room for it.
  final double size;

  /// The empty border, in modules.
  static const int quiet = 4;

  @override
  State<SakinaQr> createState() => _SakinaQrState();
}

class _SakinaQrState extends State<SakinaQr> {
  late _Grid _modules = qrModules(widget.text);

  @override
  void didUpdateWidget(SakinaQr old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _modules = qrModules(widget.text);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        image: true,
        label: widget.label,
        child: RepaintBoundary(
          child: ConstrainedBox(
            constraints: BoxConstraints.loose(Size.square(widget.size)),
            child: AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(
                painter: QrPainter(
                  modules: _modules,
                  pixel: 1 / MediaQuery.devicePixelRatioOf(context),
                  corner: SakinaShape.of(context).control,
                  light: SakinaPalette.of(context).onViewer,
                  dark: SakinaPalette.of(context).chip,
                ),
              ),
            ),
          ),
        ),
      );
}

/// Draws the plate and the modules. Public for the test that reads it back.
class QrPainter extends CustomPainter {
  const QrPainter({
    required this.modules,
    required this.pixel,
    required this.corner,
    required this.light,
    required this.dark,
  });

  final List<List<bool>> modules;

  /// One pixel of the phone.
  final double pixel;
  final double corner;
  final Color light;
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(corner)),
      Paint()..color = light,
    );
    final across = modules.length + SakinaQr.quiet * 2;
    final module = (size.width / across / pixel).floor() * pixel;
    if (module <= 0) return;
    final start =
        ((size.width - module * modules.length) / 2 / pixel).floor() * pixel;

    // One path, so that no seam shows between two dark modules.
    final path = Path();
    for (final (r, row) in modules.indexed) {
      for (var c = 0; c < row.length; c += 1) {
        if (!row[c]) continue;
        final from = c;
        while (c + 1 < row.length && row[c + 1]) {
          c += 1;
        }
        path.addRect(
          Rect.fromLTWH(
            start + from * module,
            start + r * module,
            (c - from + 1) * module,
            module,
          ),
        );
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..isAntiAlias = false
        ..color = dark,
    );
  }

  @override
  bool shouldRepaint(QrPainter old) =>
      old.modules != modules ||
      old.pixel != pixel ||
      old.corner != corner ||
      old.light != light ||
      old.dark != dark;
}
