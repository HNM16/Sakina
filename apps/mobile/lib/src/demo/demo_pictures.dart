/// The bytes behind the demo's photos, voice messages and files. Nothing is
/// added to the app as an image: the five drawings of the design kit are painted
/// when they are first asked for, in the picture colours of the theme.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../theme.dart';

/// One of `non`, `loaf`, `map`, `lola`, `kuh`, `choynak` as a PNG of
/// [width] by [height], the drawing covering all of it.
Future<Uint8List> demoDrawing(String art, int width, int height) async {
  final box = switch (art) {
    'non' => const ui.Size(240, 180),
    'map' => const ui.Size(320, 180),
    _ => const ui.Size(100, 100),
  };
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final scale = math.max(width / box.width, height / box.height);
  canvas
    ..translate((width - box.width * scale) / 2, (height - box.height * scale) / 2)
    ..scale(scale)
    ..clipRect(ui.Offset.zero & box);

  switch (art) {
    case 'non':
      _non(canvas);
    case 'loaf':
      _loaf(canvas);
    case 'map':
      _map(canvas);
    case 'lola':
      _lola(canvas);
    case 'kuh':
      _kuh(canvas);
    case 'choynak':
      _choynak(canvas);
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// [png] made [size] bytes long with a chunk that decoders pass over. A longer
/// one is given back as it is.
Uint8List padPng(Uint8List png, int size) {
  final spare = size - png.length - 12;
  if (spare < 0) return png;
  const endLength = 12; // the closing IEND chunk
  final head = png.sublist(0, png.length - endLength);
  final end = png.sublist(png.length - endLength);
  final body = Uint8List(4 + spare)..setRange(0, 4, ascii.encode('paDd'));
  final out = BytesBuilder()
    ..add(head)
    ..add(_uint32(spare))
    ..add(body)
    ..add(_uint32(_crc32(body)))
    ..add(end);
  return out.takeBytes();
}

/// Samples in a second of [demoSound], one byte each.
const _soundRate = 8000;

/// How large a sound of [seconds] is.
int demoSoundSize(int seconds) => 44 + seconds * _soundRate;

/// A voice message without a voice: a soft low tone as a WAV of [seconds], as
/// loud as [wave] says, one value of 0 to 31 for each slice. It is made here
/// and is a recording of nobody.
Uint8List demoSound(int seconds, List<int> wave) {
  final bytes = Uint8List(demoSoundSize(seconds));
  final view = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, ascii.encode('RIFF'));
  view.setUint32(4, bytes.length - 8, Endian.little);
  bytes.setRange(8, 16, ascii.encode('WAVEfmt '));
  view
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // one channel
    ..setUint32(24, _soundRate, Endian.little)
    ..setUint32(28, _soundRate, Endian.little)
    ..setUint16(32, 1, Endian.little)
    ..setUint16(34, 8, Endian.little);
  bytes.setRange(36, 40, ascii.encode('data'));
  final samples = bytes.length - 44;
  view.setUint32(40, samples, Endian.little);
  for (var i = 0; i < samples; i++) {
    // Between two slices the loudness goes over from the one to the next, so
    // that nothing clicks.
    final at = wave.isEmpty ? 0.0 : i / samples * (wave.length - 1);
    final slice = at.floor();
    final loud = wave.isEmpty
        ? 0.0
        : (wave[slice] + (wave[math.min(slice + 1, wave.length - 1)] - wave[slice]) * (at - slice)) /
            31;
    // It comes and goes softly.
    final edge = math.min(1.0, math.min(i, samples - i) / (_soundRate / 4));
    final turn = 2 * math.pi * i / _soundRate;
    final tone = math.sin(turn * 196) * 0.7 + math.sin(turn * 294) * 0.3;
    bytes[44 + i] = 128 + (tone * loud * edge * 48).round();
  }
  return bytes;
}

/// A one-page PDF of exactly [size] bytes that says it is from the demo.
Uint8List demoDocument(int size) {
  const stream = 'BT /F1 18 Tf 72 760 Td (Sakina demo) Tj ET';
  const objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
    '<< /Length ${stream.length} >>\nstream\n$stream\nendstream',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];

  Uint8List build(int padding) {
    final out = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(out.length);
      out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }
    if (padding > 0) out.write('%${' ' * (padding - 2)}\n');
    final xref = out.length;
    out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
    for (final offset in offsets) {
      out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
        'startxref\n$xref\n%%EOF\n');
    return ascii.encode(out.toString());
  }

  // The number after `startxref` grows with the padding, so measure twice.
  var padding = math.max(2, size - build(0).length);
  padding += size - build(padding).length;
  return build(math.max(2, padding));
}

Uint8List _uint32(int value) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, value);

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) == 1 ? 0xedb88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(Uint8List bytes) {
  var c = 0xffffffff;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xff] ^ (c >> 8);
  }
  return c ^ 0xffffffff;
}

// --- the drawings, shape by shape as in docs/design/app/kit/kit.js ----------

ui.Paint _fill(ui.Color color) => ui.Paint()..color = color;

ui.Paint _stroke(ui.Color color, double width) => ui.Paint()
  ..color = color
  ..style = ui.PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = ui.StrokeCap.round;

void _path(ui.Canvas canvas, String d, ui.Paint paint) =>
    canvas.drawPath(_parse(d), paint);

void _back(ui.Canvas canvas, double width, double height, ui.Color color) =>
    canvas.drawRect(ui.Rect.fromLTWH(0, 0, width, height), _fill(color));

void _circle(ui.Canvas canvas, double x, double y, double r, ui.Color color) =>
    canvas.drawCircle(ui.Offset(x, y), r, _fill(color));

void _dots(ui.Canvas canvas, double x, double y, double r, int count, double size,
    ui.Color color, [double turn = 0]) {
  for (var i = 0; i < count; i++) {
    final a = 2 * math.pi * i / count + turn;
    _circle(canvas, x + r * math.cos(a), y + r * math.sin(a), size, color);
  }
}

void _bread(ui.Canvas canvas, double x, double y, double r, ui.Color rim, ui.Color face) {
  _circle(canvas, x, y, r, rim);
  _circle(canvas, x, y, r * 0.72, face);
  _dots(canvas, x, y, 0, 1, r * 0.035, SakinaPictures.pic7);
  _dots(canvas, x, y, r * 0.17, 6, r * 0.03, SakinaPictures.pic7);
  _dots(canvas, x, y, r * 0.34, 12, r * 0.03, SakinaPictures.pic7, 0.13);
  _dots(canvas, x, y, r * 0.56, 24, r * 0.024, SakinaPictures.pic7);
}

void _non(ui.Canvas canvas) {
  _back(canvas, 240, 180, SakinaPictures.pic1);
  _path(canvas, 'M0 132 240 96V182H0Z', _fill(SakinaPictures.pic2));
  _bread(canvas, 200, 48, 58, SakinaPictures.pic5, SakinaPictures.pic6);
  _bread(canvas, 94, 98, 72, SakinaPictures.pic3, SakinaPictures.pic4);
}

void _loaf(ui.Canvas canvas) {
  _back(canvas, 100, 100, SakinaPictures.pic1);
  _path(canvas, 'M0 72 100 46V100H0Z', _fill(SakinaPictures.pic2));
  _circle(canvas, 50, 51.5, 40, SakinaPictures.pic7);
  _circle(canvas, 50, 49.5, 39.5, SakinaPictures.pic5);
  _circle(canvas, 49.4, 48.4, 36, SakinaPictures.pic3);
  _circle(canvas, 50, 50, 25.6, SakinaPictures.pic5);
  _circle(canvas, 50.6, 51, 23.6, SakinaPictures.pic4);
  _dots(canvas, 50.6, 51, 0, 1, 2.6, SakinaPictures.pic7);
  _dots(canvas, 50.6, 51, 7.2, 6, 1.8, SakinaPictures.pic7);
  _dots(canvas, 50.6, 51, 16.4, 14, 1.8, SakinaPictures.pic7, 0.2);
}

void _map(ui.Canvas canvas) {
  _back(canvas, 320, 180, SakinaPictures.picLand);
  _path(canvas, 'M-10 150C60 118 110 176 190 140S290 96 340 112V190H-10Z',
      _fill(SakinaPictures.picWater));
  _path(canvas, 'M-10 62 330 30', _stroke(SakinaPictures.picRoad, 13));
  _path(canvas, 'M52-10 74 132M128-10 146 140M206-10 220 128M274-10 286 96M-10 104 330 72',
      _stroke(SakinaPictures.picRoad, 7));
  _path(canvas, 'M133 48 211 40 220 128', _stroke(SakinaPictures.picMark, 7));
}

void _tulip(ui.Canvas canvas, double x, double y, double size, double tilt) {
  canvas
    ..save()
    ..translate(x, y)
    ..rotate(tilt * math.pi / 180)
    ..scale(size);
  _path(
    canvas,
    'M0 0C-10 0-15-6-15-15C-15-22-13-27-11-30C-6-28-2-23 0-19C2-23 6-28 11-30'
    'C13-27 15-22 15-15C15-6 10 0 0 0Z',
    _fill(SakinaPictures.picRedDeep),
  );
  _path(canvas, 'M0-33C-6-29-10.5-19-10-11C-9.5-4-5 0 0 0S9.5-4 10-11C10.5-19 6-29 0-33Z',
      _fill(SakinaPictures.picRed));
  canvas.restore();
}

void _lola(ui.Canvas canvas) {
  _back(canvas, 100, 100, SakinaPictures.pic2);
  _path(canvas, 'M50 104C49 84 50 66 50 50M47 104C42 86 32 76 27 64M54 104C60 86 69 74 73 62',
      _stroke(SakinaPictures.picLeafDeep, 3.6));
  _path(canvas, 'M50 104C28 100 14 84 11 58C30 66 46 80 50 104Z', _fill(SakinaPictures.picLeaf));
  _path(canvas, 'M50 104C70 101 86 87 91 63C72 70 56 83 50 104Z',
      _fill(SakinaPictures.picLeafDeep));
  _tulip(canvas, 27, 66, 0.95, -17);
  _tulip(canvas, 73, 63, 0.98, 16);
  _tulip(canvas, 50, 52, 1.22, 0);
}

void _kuh(ui.Canvas canvas) {
  _back(canvas, 100, 100, SakinaPictures.picSky);
  _path(canvas, 'M0 46 18 28 25 35 33 30 56 72H0Z', _fill(SakinaPictures.picRockFar));
  _path(canvas, 'M14 72 61 22 108 72Z', _fill(SakinaPictures.picRock));
  _path(canvas, 'M61 22 108 72H68L73 56 64 46Z', _fill(SakinaPictures.picRockDeep));
  _path(canvas,
      'M18 28 11 35 16 34 19 38 23 33 25 35ZM61 22 47 37 53 36 56 43 61 37 67 43 69 35 74 36Z',
      _fill(SakinaPictures.picSnow));
  _path(canvas, 'M0 71H100V100H0Z', _fill(SakinaPictures.picLake));
  _path(canvas, 'M28 71 61 100 96 71Z', _fill(SakinaPictures.picLakeDeep));
  _path(canvas, 'M0 68C18 66 32 72 52 70S82 66 100 68V73H0Z', _fill(SakinaPictures.picLeaf));
  for (final (x, y, h) in const [(20.0, 71.0, 25.0), (28.5, 72.0, 18.0), (12.5, 72.0, 16.0)]) {
    final poplar = ui.Path()
      ..moveTo(x, y - h)
      ..cubicTo(x + 4.2, y - h * 0.7, x + 4.6, y - h * 0.25, x + 1, y)
      ..lineTo(x - 1, y)
      ..cubicTo(x - 4.6, y - h * 0.25, x - 4.2, y - h * 0.7, x, y - h)
      ..close();
    canvas.drawPath(poplar, _fill(SakinaPictures.picLeafDeep));
  }
}

void _choynak(ui.Canvas canvas) {
  _back(canvas, 100, 100, SakinaPictures.pic4);
  _path(canvas, 'M0 76H100V100H0Z', _fill(SakinaPictures.picRedDeep));
  _path(canvas, 'M28 52C22 40 8 42 9 55C10 66 20 70 30 68',
      _stroke(SakinaPictures.picCobalt, 5.5));
  _path(
    canvas,
    'M61 62C70 60 70 46 80 38L87 41C79 48 80 66 64 75ZM45 36C62 36 70 46 70 58'
    'S62 76 56 78H34C28 76 20 70 20 58S28 36 45 36ZM31 38C33 29 57 29 59 38Z',
    _fill(SakinaPictures.picCobalt),
  );
  _circle(canvas, 45, 26.5, 4.6, SakinaPictures.picCobalt);
  _path(canvas, 'M33 77H57L59 83H31Z', _fill(SakinaPictures.picCobaltDeep));
  _path(canvas, 'M31 38.5H59', _stroke(SakinaPictures.pic3, 2.6));
  for (var i = 0; i < 5; i++) {
    final a = (i * 2 / 5 - 0.5) * math.pi;
    _circle(canvas, 44 + 7 * math.cos(a), 57 + 7 * math.sin(a), 7 * 0.72,
        SakinaPictures.picPorcelain);
  }
  _path(canvas, 'M62 70H92C92 80 86 85 82 86H72C68 85 62 80 62 70Z',
      _fill(SakinaPictures.picPorcelain));
  _circle(canvas, 44, 57, 4.3, SakinaPictures.pic3);
  _path(canvas, 'M71 85H83V88H71Z', _fill(SakinaPictures.picCobalt));
  _path(canvas, 'M63.5 75H90.5', _stroke(SakinaPictures.picCobalt, 3));
  canvas
    ..drawOval(ui.Rect.fromCenter(center: const ui.Offset(77, 70), width: 30, height: 6.4),
        _fill(SakinaPictures.picPorcelain))
    ..drawOval(ui.Rect.fromCenter(center: const ui.Offset(77, 70), width: 24, height: 4),
        _fill(SakinaPictures.pic5));
}

/// The part of SVG path data the drawings use: M L H V C S Z, absolute only.
ui.Path _parse(String d) {
  final path = ui.Path();
  final tokens = RegExp(r'[MLHVCSZ]|-?(?:\d+\.?\d*|\.\d+)')
      .allMatches(d)
      .map((m) => m[0]!)
      .toList();
  var at = 0;
  var command = 'M';
  var x = 0.0;
  var y = 0.0;
  // The last control point of a curve, mirrored by S.
  double? cx;
  double? cy;

  double next() => double.parse(tokens[at++]);

  while (at < tokens.length) {
    if ('MLHVCSZ'.contains(tokens[at])) command = tokens[at++];
    var curved = false;
    switch (command) {
      case 'M':
        x = next();
        y = next();
        path.moveTo(x, y);
        // Further pairs after a move are lines.
        command = 'L';
      case 'L':
        x = next();
        y = next();
        path.lineTo(x, y);
      case 'H':
        x = next();
        path.lineTo(x, y);
      case 'V':
        y = next();
        path.lineTo(x, y);
      case 'C' || 'S':
        final x1 = command == 'C' ? next() : 2 * x - (cx ?? x);
        final y1 = command == 'C' ? next() : 2 * y - (cy ?? y);
        final x2 = next();
        final y2 = next();
        x = next();
        y = next();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cx = x2;
        cy = y2;
        curved = true;
      case 'Z':
        path.close();
    }
    if (!curved) cx = cy = null;
  }
  return path;
}
