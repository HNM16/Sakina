// The photo of a person or of a room, large.
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../photo_store.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../section.dart';

/// A photo is being opened: a second press meanwhile opens nothing more.
bool _opening = false;

/// Opens the photo by the same movement as any page. It is read and decoded
/// before the page moves, so that nothing is decoded while it does.
Future<void> openPhoto(
  BuildContext context,
  SectionScope scope, {
  required String name,
  required String photoKey,
}) async {
  if (_opening) return;
  _opening = true;
  try {
    final file = await scope.photos.file(photoKey, PhotoSize.large) ??
        await scope.photos.file(photoKey, PhotoSize.small);
    if (file == null || !context.mounted) return;
    await precacheImage(FileImage(file), context, onError: (err, stack) {});
    if (!context.mounted) return;
    Navigator.of(context)
        .push<void>(
          SakinaPageRoute(builder: (_) => PhotoPage(name: name, photo: file)),
        )
        .ignore();
  } finally {
    _opening = false;
  }
}

class PhotoPage extends StatelessWidget {
  const PhotoPage({super.key, required this.name, required this.photo});

  final String name;
  final File photo;

  @override
  Widget build(BuildContext context) => SakinaPage.fixed(
        title: SakinaTitle(name),
        ground: SakinaGround.plain,
        body: Center(
          child: Semantics(
            image: true,
            label: name,
            child: Image.file(
              photo,
              width: double.infinity,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              gaplessPlayback: true,
            ),
          ),
        ),
      );
}
