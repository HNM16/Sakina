/// Words as a search compares them.
///
/// Many people write Tajik on a Russian keyboard: «сухбат» for «сӯҳбат». Both
/// the text and what is looked for are folded to the same plain letters, so
/// that a word is found whichever keyboard wrote either of them.
library;

import 'models.dart';

const _plain = <int, String>{
  0x0451: 'е', // ё
  0x0493: 'г', // ғ
  0x04e3: 'и', // ӣ
  0x049b: 'к', // қ
  0x04ef: 'у', // ӯ
  0x04b3: 'х', // ҳ
  0x04b7: 'ч', // ҷ
};

/// Marks that some keyboards send after the letter they stand over: у and a
/// macron for ӯ.
const _macron = 0x0304;
const _dots = 0x0308;
const _breve = 0x0306;

/// [text] in small letters, ё as е and the six Tajik letters as the Russian
/// ones that stand for them, each run of spaces as one space.
String foldWords(String text) {
  final out = StringBuffer();
  // The last letter waits for the mark that may follow it.
  int? held;
  var space = false;
  for (final rune in text.toLowerCase().runes) {
    if (rune == _macron || rune == _dots) continue;
    if (rune == _breve) {
      if (held == 0x438) held = 0x439; // и and a breve are й
      continue;
    }
    if (held != null) _write(out, held);
    held = null;
    if (rune <= 0x20 || rune == 0xa0 || rune == 0x202f || rune == 0x2028 || rune == 0x2029) {
      space = out.isNotEmpty;
      continue;
    }
    if (space) out.write(' ');
    space = false;
    held = rune;
  }
  if (held != null) _write(out, held);
  return out.toString();
}

void _write(StringBuffer out, int rune) {
  final plain = _plain[rune];
  if (plain == null) {
    out.writeCharCode(rune);
  } else {
    out.write(plain);
  }
}

/// The words of a question, folded, without the empty ones. A leading @ is
/// kept: it asks for a name.
List<String> wordsOf(String question) =>
    foldWords(question).split(' ').where((word) => word.isNotEmpty).toSet().toList();

/// Whether each of [words] is somewhere in [folded].
bool holdsAll(String folded, List<String> words) => words.every(folded.contains);

/// What of a message can be searched, folded: its text, or the caption and the
/// name of its file. Empty for a deleted message, a notice and a voice, in
/// which there is nothing to find.
String foldOf(Message message) {
  if (message.deleted) return '';
  return switch (message.type) {
    'text' => foldWords(message.text),
    'media' => foldWords([
        message.caption ?? '',
        // A photo's name is the camera's and not the person's.
        if (message.mediaKind != 'image') message.mediaName ?? '',
      ].join(' ')),
    _ => '',
  };
}
