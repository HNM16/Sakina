import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/sections/chats/chat_words.dart';

import '../fakes.dart';

// What the list says of a chat under its name, and who is typing in it.

String? _names(String id) => {'u1': 'Нозанин Шарипова', 'u2': 'Фаррух'}[id];

void main() {
  final ru = words('ru');
  ChatLine line(ChatSummary chat, {String? draft, String language = 'ru'}) =>
      chatLine(
        words(language),
        chat,
        selfId: 'me',
        nameOf: _names,
        draft: draft == null ? null : Draft(text: draft, at: noon),
      );

  group('one line of a chat', () {
    test('names the writer in a group, by the first name', () {
      final said = line(chat(lastMessage: text('Каме дер мекунем')));
      expect(said.who, 'Нозанин');
      expect(said.text, 'Каме дер мекунем');
      expect(said.words, 'Нозанин: Каме дер мекунем');
      expect(said.icon, isNull);
    });

    test('calls one\'s own «Вы» in a group and nothing between two', () {
      final mine = text('Ҳа', from: 'me');
      expect(line(chat(lastMessage: mine)).who, 'Вы');
      expect(line(chat(lastMessage: mine), language: 'tg').who, 'Шумо');
      expect(line(chat(lastMessage: mine), language: 'en').who, 'You');
      expect(line(chat(kind: 'direct', lastMessage: mine)).who, isNull);
      expect(line(chat(kind: 'channel', lastMessage: text('Нав'))).who, isNull);
    });

    test('says that a recording waits, before what was typed', () {
      final said = chatLine(
        ru,
        chat(lastMessage: text('Салом')),
        selfId: 'me',
        nameOf: _names,
        draft: Draft(text: 'и ещё', at: noon, voiceMs: 19400),
      );
      expect(said.who, 'Черновик');
      expect(said.icon, SakinaIcons.mic);
      expect(said.text, 'Голосовое, 0:19');
      expect(said.isDraft, isTrue);
    });

    test('is one line, whatever was typed', () {
      final said = line(chat(lastMessage: text('  Аввал\n\n  дуюм\tсеюм ')));
      expect(said.text, 'Аввал дуюм сеюм');
    });

    test('shows a draft before the last message', () {
      final said = line(chat(lastMessage: text('Ҳа')), draft: 'Ман\nмеоям');
      expect(said.isDraft, isTrue);
      expect(said.words, 'Черновик: Ман меоям');
      // Nothing but spaces was typed.
      expect(
          line(chat(lastMessage: text('Ҳа')), draft: ' \n').isDraft, isFalse);
    });

    test('shows what did not go before a draft', () {
      final lost = text('Ба бобо гӯед', from: 'me', state: MessageState.failed);
      final said = line(chat(lastMessage: lost), draft: 'Ман меоям');
      expect(said.failed, isTrue);
      expect(said.isDraft, isFalse);
      expect(said.text, 'Ба бобо гӯед');
    });

    test('says what it is where there are no words', () {
      final photo = line(chat(lastMessage: attachment('image')));
      expect((photo.icon, photo.text), (SakinaIcons.photo, 'Фото'));
      final named = line(
        chat(lastMessage: attachment('image', caption: 'Имрӯз нон пухтам')),
      );
      expect((named.icon, named.text), (SakinaIcons.photo, 'Имрӯз нон пухтам'));
      final video = line(chat(lastMessage: attachment('video')));
      expect((video.icon, video.text), (SakinaIcons.video, 'Видео'));
      final file = line(chat(lastMessage: attachment('file')));
      expect((file.icon, file.text), (SakinaIcons.file, 'ҳуҷҷат.pdf'));
    });

    test('is a sentence for what the service says, without a writer', () {
      final said = line(
        chat(
            lastMessage:
                service('member_added', {'first': 'u2', 'count': '1'})),
      );
      expect(said.who, isNull);
      expect(said.text, 'Нозанин Шарипова добавляет в группу: Фаррух');
    });

    test('is empty where nothing was said, or it was deleted', () {
      expect(line(chat()).text, isEmpty);
      expect(line(chat(lastMessage: text('x', deleted: true))).text, isEmpty);
    });
  });

  group('typing', () {
    String? say(ChatSummary chat, List<String> who, [String language = 'ru']) =>
        typingWords(words(language), chat, typing: who, nameOf: _names);

    test('is the word alone between two', () {
      final two = chat(kind: 'direct', members: const [me, nozanin]);
      expect(say(two, ['u1']), 'печатает…');
      expect(say(two, ['u1'], 'tg'), 'менависад…');
      expect(say(two, ['u1'], 'en'), 'typing…');
      expect(say(two, []), isNull);
    });

    test('has a first name before it in a group, tied to the word', () {
      expect(say(chat(), ['u1']), 'Нозанин\u00a0печатает…');
      expect(say(chat(), ['u2', 'u1']), 'Фаррух\u00a0печатает…');
    });
  });

  test('a first name is the first word of a name', () {
    expect(firstNameOf('Нозанин Шарипова'), 'Нозанин');
    expect(firstNameOf('  Фаррух '), 'Фаррух');
    expect(firstNameOf('Ҷамшед, бригадир'), 'Ҷамшед');
    expect(ru.t('typing'), 'печатает…');
  });
}
