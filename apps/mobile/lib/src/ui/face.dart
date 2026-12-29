import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models.dart';
import '../photo_store.dart';
import '../theme.dart';
import 'icons.dart';
import 'person.dart';
import 'sections/section.dart';

/// The colour that is one person's, or one room's, wherever they are met. It is
/// chosen by the id alone, so it is the same on every phone and for ever.
SakinaGlaze _glazeOf(BuildContext context, String id) {
  // FNV-1a, 32 bits. The three figures before the id shuffle the six colours
  // and may never be changed: everybody's colour would change with them.
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode('427:$id')) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  final glazes = SakinaPalette.of(context).glazes;
  return glazes[(hash >> 8) % glazes.length];
}

/// The ground of the face of [id].
Color faceColor(BuildContext context, String id) =>
    _glazeOf(context, id).ground;

/// The name of [id] over a message: the same colour, as light or as dark as
/// words need to be read there.
Color authorColor(BuildContext context, String id) =>
    _glazeOf(context, id).words(SakinaPalette.of(context));

/// The picture that stands for a person or a room: their photo where there is
/// one, or the first letter of the name on the colour that is theirs.
///
/// A person's is round, a group's and a channel's is a square with soft
/// corners. The letter is there until the photo is, in the same size, so
/// nothing jumps or flashes. It is decoration beside the name, and a screen
/// reader passes over it.
class SakinaFace extends StatefulWidget {
  const SakinaFace({
    super.key,
    required this.photos,
    required this.id,
    required this.name,
    this.photoKey,
    this.size = 52,
    this.room = false,
    this.file,
  });

  /// The face of a chat: of the other person where there is one, of the room
  /// otherwise.
  factory SakinaFace.chat({
    Key? key,
    required SectionScope scope,
    required ChatSummary chat,
    required String name,
    double size = 52,
  }) {
    final other = chat.isDirect
        ? chat.members
            .where((member) => member.id != scope.repository.selfId)
            .firstOrNull
        : null;
    return SakinaFace(
      key: key,
      photos: scope.photos,
      id: other?.id ?? chat.id,
      name: name,
      photoKey: chat.isDirect ? other?.avatarKey : chat.avatarKey,
      size: size,
      room: !chat.isDirect,
    );
  }

  factory SakinaFace.person({
    Key? key,
    required SectionScope scope,
    required PublicUser user,
    String? name,
    double size = 52,
  }) =>
      SakinaFace(
        key: key,
        photos: scope.photos,
        id: user.id,
        name: name ?? user.displayName,
        photoKey: user.avatarKey,
        size: size,
      );

  final PhotoStore photos;
  final String id;

  /// Empty: nobody any more, or somebody without a name. A sign stands there
  /// then, not a letter.
  final String name;

  /// Names the photo in the store. Null: there is none.
  final String? photoKey;
  final double size;

  /// A group or a channel.
  final bool room;

  /// A photo of this phone, chosen and not sent yet. It goes before the other.
  final File? file;

  /// Up to so many real pixels the small copy is enough.
  static const double smallUpTo = 160;

  @override
  State<SakinaFace> createState() => _SakinaFaceState();
}

class _SakinaFaceState extends State<SakinaFace> {
  /// The files that were found, so that a face drawn again has its photo in the
  /// first frame.
  static final _found = Expando<Map<(String, PhotoSize), File>>();

  File? _photo;
  (String, PhotoSize)? _asked;

  Map<(String, PhotoSize), File> get _files => _found[widget.photos] ??= {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ask();
  }

  @override
  void didUpdateWidget(SakinaFace old) {
    super.didUpdateWidget(old);
    if (old.photos != widget.photos) _asked = null;
    _ask();
  }

  void _ask() {
    final key = widget.photoKey;
    if (key == null || key.isEmpty || widget.file != null) {
      _asked = _photo = null;
      return;
    }
    final real = widget.size * MediaQuery.devicePixelRatioOf(context);
    final wanted = (
      key,
      real <= SakinaFace.smallUpTo ? PhotoSize.small : PhotoSize.large,
    );
    if (wanted == _asked) return;
    _asked = wanted;
    // The other size of the same photo stands there meanwhile, if it is known.
    _photo = _files[wanted] ??
        _files[(key, PhotoSize.small)] ??
        _files[(key, PhotoSize.large)];
    if (_files.containsKey(wanted)) return;
    widget.photos.file(key, wanted.$2).then((file) {
      if (file == null) return;
      _files[wanted] = file;
      if (mounted && _asked == wanted) setState(() => _photo = file);
    });
  }

  /// The file is gone or is not a picture: it is looked for again next time.
  void _lost() {
    final asked = _asked;
    if (asked != null) _files.remove(asked);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final size = widget.size;
    final name = widget.name.trim();
    final glaze = _glazeOf(context, widget.id);

    final letter = ColoredBox(
      color: name.isEmpty ? palette.raised : glaze.ground,
      child: Center(
        child: name.isEmpty
            ? Icon(SakinaIcons.nobody, size: size / 2, color: palette.mountain)
            : Text(
                faceLetter(name),
                textScaler: TextScaler.noScaling,
                style: SakinaType.row.copyWith(
                  fontSize: size * .42,
                  fontWeight: FontWeight.w500,
                  height: 1,
                  color: glaze.ink,
                ),
              ),
      ),
    );

    final photo = widget.file ?? _photo;
    // Half as much again, so that the shorter side of a photo that is not
    // square still has a pixel for every pixel of the face.
    final pixels = (size * 1.5 * MediaQuery.devicePixelRatioOf(context)).ceil();
    final picture = photo == null
        ? letter
        : Image(
            image: ResizeImage(
              FileImage(photo),
              width: pixels,
              height: pixels,
              policy: ResizeImagePolicy.fit,
            ),
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            frameBuilder: (context, child, frame, atOnce) =>
                atOnce || frame != null ? child : letter,
            errorBuilder: (context, error, stack) {
              _lost();
              return letter;
            },
          );

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            widget.room ? SakinaShape.room(size) : size / 2,
          ),
          child: picture,
        ),
      ),
    );
  }
}

/// The letter that stands for [name]: its first letter, or its first sign when
/// it has no letters.
String faceLetter(String name) =>
    (RegExp(r'\p{L}', unicode: true).firstMatch(name)?.group(0) ??
            initialOf(name))
        .toUpperCase();
