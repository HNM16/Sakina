// A JPEG as it is, without the blocks a camera writes the place, the time and
// itself into. Its pixels are not touched.
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../../media_service.dart';

/// [photo] as it is sent at its full size: the same picture, in a file of its
/// own beside it. Null where it cannot be made: it is then not offered.
///
/// What is not a JPEG goes as the phone gave it.
Future<PickedMedia?> fullSize(PickedMedia photo) async {
  if (photo.mime != 'image/jpeg') return photo;
  try {
    final path = p.join(photo.file.parent.path, '${p.basenameWithoutExtension(photo.name)}.full-${photo.size}.jpg');
    final from = photo.file.path;
    final size = await Isolate.run(() {
      final kept = withoutPlace(File(from).readAsBytesSync());
      if (kept == null) return null;
      File(path).writeAsBytesSync(kept);
      return kept.length;
    });
    if (size == null) return null;
    return PickedMedia(
      file: File(path),
      name: photo.name,
      mime: photo.mime,
      size: size,
      width: photo.width,
      height: photo.height,
    );
  } on FileSystemException {
    return null;
  }
}

/// The JPEG [bytes] with its pictures, tables and colours, and which way up it
/// is held; nothing else, and nothing after its end. Null for what is not a
/// whole JPEG.
Uint8List? withoutPlace(Uint8List bytes) {
  final length = bytes.length;
  if (length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  final kept = BytesBuilder(copy: false);
  final picture = <Uint8List>[];
  int? turned;

  bool starts(int at, String with_) {
    if (at + with_.length > length) return false;
    for (var i = 0; i < with_.length; i++) {
      if (bytes[at + i] != with_.codeUnitAt(i)) return false;
    }
    return true;
  }

  var at = 2;
  while (at + 1 < length) {
    if (bytes[at] != 0xFF) return null;
    final marker = bytes[at + 1];
    if (marker == 0xFF) {
      at += 1;
      continue;
    }
    if (marker == 0xD9) {
      kept.add(const [0xFF, 0xD8]);
      final way = turned;
      if (way != null && way > 1 && way <= 8) kept.add(_wayUp(way));
      picture.forEach(kept.add);
      kept.add(const [0xFF, 0xD9]);
      return kept.takeBytes();
    }
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      picture.add(Uint8List.sublistView(bytes, at, at + 2));
      at += 2;
      continue;
    }
    if (at + 3 >= length) return null;
    final size = bytes[at + 2] << 8 | bytes[at + 3];
    var end = at + 2 + size;
    if (size < 2 || end > length) return null;

    final bool stays;
    if (marker == 0xE0) {
      stays = starts(at + 4, 'JFIF\u0000');
    } else if (marker == 0xE2) {
      stays = starts(at + 4, 'ICC_PROFILE\u0000');
    } else if (marker == 0xEE) {
      stays = starts(at + 4, 'Adobe');
    } else if (marker >= 0xE0 && marker <= 0xEF || marker == 0xFE) {
      if (marker == 0xE1 && starts(at + 4, 'Exif\u0000\u0000')) {
        turned ??= _wayOf(Uint8List.sublistView(bytes, at + 10, end));
      }
      stays = false;
    } else {
      stays = true;
    }

    if (marker == 0xDA) {
      // The picture itself follows, up to the next marker that is not part of it.
      while (end + 1 < length) {
        if (bytes[end] == 0xFF) {
          final next = bytes[end + 1];
          if (next != 0x00 && next != 0xFF && !(next >= 0xD0 && next <= 0xD7)) break;
        }
        end += 1;
      }
    }
    if (stays) picture.add(Uint8List.sublistView(bytes, at, end));
    at = end;
  }
  return null;
}

/// The orientation written in the TIFF block of an Exif segment.
int? _wayOf(Uint8List tiff) {
  if (tiff.length < 8) return null;
  final data = ByteData.sublistView(tiff);
  final order = tiff[0] == 0x49 ? Endian.little : Endian.big;
  final first = data.getUint32(4, order);
  if (first + 2 > tiff.length) return null;
  final entries = data.getUint16(first, order);
  for (var i = 0; i < entries; i++) {
    final entry = first + 2 + i * 12;
    if (entry + 12 > tiff.length) return null;
    if (data.getUint16(entry, order) == 0x0112) return data.getUint16(entry + 8, order);
  }
  return null;
}

/// An Exif segment that says which way up, and nothing more.
List<int> _wayUp(int way) => [
      0xFF, 0xE1, 0x00, 0x22, //
      0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // Exif
      0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08, // big-endian TIFF
      0x00, 0x01, // one entry
      0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, way, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, // no further block
    ];
