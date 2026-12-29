// Where the file of a message stands on this phone, and the ways to bring it.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../../api_exception.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../settings.dart';
import '../../../../when.dart';
import '../../../../l10n.dart';
import '../../section.dart';

/// Where the file of a message stands.
enum Held {
  /// It is this phone's own and waits to be taken to storage.
  sending,
  here,

  /// It is in storage and not on this phone.
  away,
  loading,

  /// It was asked for and did not come.
  failed,
}

/// What this phone knows of the file of [message] without waiting. [file] is
/// null where it is not on the phone, and for a moment after a start where it
/// is and was not looked at yet.
({Held held, File? file}) heldOf(MediaService media, Message message) {
  final here = message.here;
  if (here != null) return (held: Held.sending, file: media.waitingNow(here));
  final key = message.mediaKey;
  if (key == null) return (held: message.from != null ? Held.sending : Held.away, file: null);
  return switch (media.stateOf(key)) {
    LoadState.loading => (held: Held.loading, file: null),
    LoadState.failed => (held: Held.failed, file: null),
    LoadState.here => (held: Held.here, file: media.known(key)),
    LoadState.absent => (held: Held.away, file: null),
  };
}

/// What a person stopped on its way is not asked for again by itself.
final _stopped = Expando<Set<String>>();

Set<String> _stoppedBy(MediaService media) => _stopped[media] ??= {};

bool wasStopped(MediaService media, String key) => _stoppedBy(media).contains(key);

/// Brings the file under [key]. Gives null when it did not come: the media
/// service has said so by then, and whoever shows it draws that.
Future<File?> bring(
  SectionScope scope,
  Message message, {
  required String key,
  required LoadSort sort,
  int? size,
}) async {
  _stoppedBy(scope.media).remove(key);
  try {
    return await scope.media.localFile(
      chatId: message.chatId,
      key: key,
      size: size != null && size > 0 ? size : null,
      sort: sort,
    );
  } catch (err) {
    // The kind of failure only: what is shown is a sentence.
    debugPrint('a file was not downloaded '
        '(${err is ApiException ? err.code : err.runtimeType})');
    return null;
  }
}

/// Stops a file on its way here.
void stopBringing(SectionScope scope, String key) {
  _stoppedBy(scope.media).add(key);
  unawaited(scope.media.stopLoading(key));
}

LoadSort sortOf(Message message) => switch (message.mediaKind) {
      'image' => LoadSort.photos,
      'video' => LoadSort.videos,
      _ => LoadSort.files,
    };

/// How much of [total] bytes is done, as two numbers of one unit: «1,2 / 3,1 МБ».
String shareWords(L10n l10n, int done, int total) {
  final whole = sizeWords(l10n, total).split('\u00a0');
  final number = whole.first;
  final unit = whole.length > 1 ? whole.last : '';
  final each = switch (unit) {
    'КБ' || 'KB' => 1024,
    'МБ' || 'MB' => 1024 * 1024,
    'ГБ' || 'GB' => 1024 * 1024 * 1024,
    _ => 1,
  };
  final value = done.clamp(0, total) / each;
  final part = number.contains(',') || number.contains('.')
      ? value.toStringAsFixed(1)
      : value.round().toString();
  final shown = number.contains(',') ? part.replaceFirst('.', ',') : part;
  return '$shown / $number\u00a0$unit';
}
