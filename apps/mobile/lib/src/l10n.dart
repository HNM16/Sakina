import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'l10n_screens.dart';

/// Strings, Russian first.
///
/// A lookup table rather than generated ARB files, because M0 has fifteen
/// strings and the build-time codegen is not yet earning its keep. The point of
/// having it on day one is the discipline: no literal user-facing text in a
/// widget, ever. Swapping this for `flutter_localizations` + ARB later is then a
/// mechanical change instead of an audit of every screen.
///
/// Russian is the default, Tajik second, English third. That ordering is a
/// product decision, not a linguistic one: Russian is the language the whole
/// target audience can read — in Dushanbe, across the generations that were
/// schooled in it, and above all among the migrant workers in Russia who are a
/// large share of who this app is for. Tajik is the language of the country and
/// the reason the font choice is non-negotiable (ғ ӣ қ ӯ ҳ ҷ), so it is one tap
/// away rather than buried. English is for the diaspora and for us.
///
/// A user whose phone is set to neither lands on Russian, because guessing
/// Tajik for a Kazakh or Uzbek phone helps nobody. [supportedLocales] is
/// ordered, and Flutter's resolution falls through to the first entry, so the
/// order below IS the policy.
class L10n {
  const L10n(this.locale);

  final Locale locale;

  static const supportedLocales = [
    Locale('ru'),
    Locale('tg'),
    Locale('en'),
  ];

  /// The language names, each written in its own language. Never translate
  /// these — a picker that says "Russian" to someone who only reads Tajik is
  /// useless, which is why every real language switcher on earth is endonymic.
  static const languageNames = <String, String>{
    'ru': 'Русский',
    'tg': 'Тоҷикӣ',
    'en': 'English',
  };

  static const fallbackLanguage = 'ru';

  static L10n of(BuildContext context) => L10n(Localizations.localeOf(context));

  /// The words the approved design does not have. A word it has is taken from
  /// [screenWords] and is not written here a second time.
  static const _strings = <String, Map<String, String>>{
    'sign_in_subtitle': {
      'tg': 'Барои вуруд почтаи электронии худро ворид кунед',
      'ru': 'Введите вашу почту, чтобы войти',
      'en': 'Enter your email to sign in',
    },
    'email_title': {
      'tg': 'Почтаи электронӣ',
      'ru': 'Электронная почта',
      'en': 'Email',
    },
    'email_hint': {
      'tg': 'nekruz@example.com',
      'ru': 'nekruz@example.com',
      'en': 'nekruz@example.com',
    },
    'email_invalid': {
      'tg': 'Суроғаи почта нодуруст аст',
      'ru': 'Неверный адрес почты',
      'en': "That doesn't look like an email address",
    },
    'code_sent_to': {
      'tg': 'Мо рамзро фиристодем ба',
      'ru': 'Мы отправили код на',
      'en': 'We sent a code to',
    },
    'invite_hint': {
      'tg': 'Аз дӯсте, ки аллакай дар Сакина аст',
      'ru': 'От друга, который уже в Сакина',
      'en': 'From a friend already on Sakina',
    },
    'continue': {'tg': 'Идома', 'ru': 'Продолжить', 'en': 'Continue'},
    'code_title': {'tg': 'Рамзи тасдиқ', 'ru': 'Код подтверждения', 'en': 'Confirmation code'},
    'code_hint': {
      'tg': 'Рамзи 6-рақамаро ворид кунед',
      'ru': 'Введите 6-значный код',
      'en': 'Enter the 6-digit code',
    },
    'calls_empty_title': {
      'ru': 'Звонков пока нет',
      'tg': 'Ҳанӯз зангҳо нестанд',
      'en': 'No calls yet',
    },
    // Says what it is rather than pretending: calls are designed in
    // docs/CALLS.md and not built. An invented call log would be a lie.
    'calls_empty_body': {
      'ru': 'Звонки появятся здесь, когда мы их включим.',
      'tg': 'Зангҳо баъди фаъол шуданашон дар ин ҷо пайдо мешаванд.',
      'en': 'Calls will appear here once they are switched on.',
    },
    'explore_empty_title': {
      'ru': 'Обзор скоро откроется',
      'tg': 'Кашф ба зудӣ кушода мешавад',
      'en': 'Explore is on its way',
    },
    'explore_empty_body': {
      'ru': 'Каналы, публикации и видео — в одном месте.',
      'tg': 'Шабакаҳо, паёмҳо ва видео — дар як ҷо.',
      'en': 'Channels, posts and video, in one place.',
    },
    'profile_unnamed': {
      'ru': 'Без имени',
      'tg': 'Бе ном',
      'en': 'Unnamed',
    },
    'profile_copy_id': {
      'ru': 'Скопировать ID',
      'tg': 'Нусхаи ID',
      'en': 'Copy ID',
    },
    'profile_id_copied': {
      'ru': 'ID скопирован',
      'tg': 'ID нусха шуд',
      'en': 'ID copied',
    },
    'no_chats': {
      'tg': 'Ҳанӯз сӯҳбате нест',
      'ru': 'Пока нет чатов',
      'en': 'No chats yet',
    },
    'message_hint': {'tg': 'Паём...', 'ru': 'Сообщение...', 'en': 'Message...'},
    'connecting': {'tg': 'Пайвастшавӣ...', 'ru': 'Подключение...', 'en': 'Connecting...'},
    'offline': {'tg': 'Офлайн', 'ru': 'Не в сети', 'en': 'Offline'},
    'typing': {'tg': 'менависад...', 'ru': 'печатает...', 'en': 'typing...'},
    'peer_id_hint': {
      'tg': 'ID-и корбарро ворид кунед',
      'ru': 'Введите ID пользователя',
      'en': 'Enter a user ID',
    },
    'push_new_message': {
      'tg': 'Паёми нав',
      'ru': 'Новое сообщение',
      'en': 'New message',
    },

    // ---------------------------------------------------------------------
    // Groups, channels and attachments.
    //
    // Written in all three, not machine-translated. Where Tajik and Russian
    // differ in length the Tajik is the one to size buttons against — it is
    // reliably the longest, which is why CLAUDE.md says to check layouts
    // against it.
    // ---------------------------------------------------------------------
    'join_channel': {
      'ru': 'Подписаться на канал',
      'tg': 'Обуна ба шабака',
      'en': 'Join a channel',
    },

    'group_name': {'ru': 'Название группы', 'tg': 'Номи гурӯҳ', 'en': 'Group name'},
    'channel_name': {'ru': 'Название канала', 'tg': 'Номи шабака', 'en': 'Channel name'},
    'channel_name_hint': {
      'ru': 'Новости Душанбе',
      'tg': 'Хабарҳои Душанбе',
      'en': 'Dushanbe news',
    },
    'chat_description': {'ru': 'Описание', 'tg': 'Тавсиф', 'en': 'Description'},
    'chat_description_hint': {
      'ru': 'Необязательно',
      'tg': 'Ихтиёрӣ',
      'en': 'Optional',
    },
    'channel_handle': {'ru': 'Публичная ссылка', 'tg': 'Пайванди оммавӣ', 'en': 'Public link'},
    'channel_handle_help': {
      'ru': 'Латиница, цифры и _. Так канал найдут по ссылке.',
      'tg': 'Ҳарфҳои лотинӣ, рақамҳо ва _. Бо ин пайванд шабакаро меёбанд.',
      'en': 'Latin letters, digits and _. This is how people find the channel.',
    },
    'channel_handle_invalid': {
      'ru': 'От 5 до 32 символов: a-z, 0-9 и _',
      'tg': 'Аз 5 то 32 аломат: a-z, 0-9 ва _',
      'en': '5 to 32 characters: a-z, 0-9 and _',
    },
    'channel_private_note': {
      'ru': 'Без ссылки канал будет закрытым — подписчиков добавляете вы.',
      'tg': 'Бе пайванд шабака пӯшида мешавад — обуначиёнро шумо илова мекунед.',
      'en': 'Without a link the channel stays private and you add subscribers yourself.',
    },

    'members': {'ru': 'Участники', 'tg': 'Аъзоён', 'en': 'Members'},
    'subscribers': {'ru': 'Подписчики', 'tg': 'Обуначиён', 'en': 'Subscribers'},
    'add_by_id': {
      'ru': 'Вставьте id пользователя',
      'tg': 'Идентификатори корбарро гузоред',
      'en': 'Paste a user id',
    },
    'no_one_yet': {
      'ru': 'Пока никого. Добавьте хотя бы одного человека.',
      'tg': 'Ҳанӯз касе нест. Ақаллан як нафарро илова кунед.',
      'en': 'Nobody yet. Add at least one person.',
    },

    'create': {'ru': 'Создать', 'tg': 'Сохтан', 'en': 'Create'},

    'read_only_channel': {
      'ru': 'Только администраторы могут писать здесь',
      'tg': 'Танҳо мудирон метавонанд дар ин ҷо нависанд',
      'en': 'Only admins can post here',
    },

    'attachment': {'ru': 'Вложение', 'tg': 'Замима', 'en': 'Attachment'},
    'from_camera': {'ru': 'Камера', 'tg': 'Камера', 'en': 'Camera'},
    'from_gallery': {'ru': 'Галерея', 'tg': 'Галерея', 'en': 'Gallery'},
    'system_event': {'ru': 'Событие', 'tg': 'Рӯйдод', 'en': 'Update'},

    'loading': {'ru': 'Загрузка…', 'tg': 'Боркунӣ…', 'en': 'Loading…'},

    // Message actions and replies (backlog A7/A8).
    'message_unavailable': {
      'ru': 'Сообщение недоступно',
      'tg': 'Паём дастрас нест',
      'en': 'Message unavailable',
    },
    'someone': {'ru': 'Кто-то', 'tg': 'Касе', 'en': 'Someone'},

    // ---------------------------------------------------------------------
    // Sentences the approved design does not have. Keys begin with `app.`.
    // No name is declined: a sentence is built round it.
    // ---------------------------------------------------------------------
    'app.not_sent_again': {
      'ru': 'Не отправлено. Повторить',
      'tg': 'Фиристода нашуд. Аз нав кӯшиш кардан',
      'en': 'Not sent. Try again',
    },
    'app.not_kept': {
      'ru': 'Сообщение не сохранилось. Возможно, на телефоне нет места: освободите его и попробуйте ещё раз.',
      'tg': 'Паём нигоҳ дошта нашуд. Шояд дар телефон ҷой нест: ҷой холӣ кунед ва аз нав кӯшиш кунед.',
      'en': 'The message was not saved. The phone may be out of space: free some up and try again.',
    },
    'app.file_failed': {
      'ru': 'Файл не скачался. Нажмите, чтобы попробовать ещё раз.',
      'tg': 'Файл боргирӣ нашуд. Барои аз нав кӯшиш кардан пахш кунед.',
      'en': 'The file did not download. Tap to try again.',
    },
    'app.file_cannot_open': {
      'ru': 'Нечем открыть файл «{name}»: в телефоне нет подходящего приложения.',
      'tg': 'Файли «{name}» кушода намешавад: дар телефон барномаи мувофиқ нест.',
      'en': 'No app on this phone can open “{name}”.',
    },
    'app.big_file': {
      'ru': 'Большой файл, {size}. Отправить?',
      'tg': 'Файли калон, {size}. Фиристода шавад?',
      'en': 'A large file, {size}. Send it?',
    },
    'app.first_list_failed': {
      'ru': 'Чаты не загрузились. Проверьте связь и попробуйте ещё раз.',
      'tg': 'Сӯҳбатҳо бор нашуданд. Алоқаро санҷед ва аз нав кӯшиш кунед.',
      'en': 'Your chats did not load. Check your connection and try again.',
    },
    'app.close_reply': {'ru': 'Убрать ответ', 'tg': 'Бекор кардани ҷавоб', 'en': 'Cancel reply'},
    'app.reply_to': {'ru': 'Ответ: {name}', 'tg': 'Ҷавоб ба {name}', 'en': 'Reply to {name}'},
    'app.photo_from': {'ru': '{name}: фото', 'tg': '{name}: акс', 'en': 'Photo from {name}'},
    'app.video_from': {'ru': '{name}: видео', 'tg': '{name}: видео', 'en': 'Video from {name}'},
    'app.file_from': {
      'ru': '{name}: файл {file}',
      'tg': '{name}: файли {file}',
      'en': 'File from {name}: {file}',
    },
    'app.sys_group_created': {
      'ru': '{by} создаёт группу',
      'tg': '{by} гурӯҳро сохт',
      'en': '{by} created the group',
    },
    'app.sys_channel_renamed': {
      'ru': 'Теперь канал называется «{title}»',
      'tg': 'Номи нави канал: «{title}»',
      'en': 'The channel is now called “{title}”',
    },
    'app.sys_other': {
      'ru': 'В чате что-то изменилось',
      'tg': 'Дар сӯҳбат чизе тағйир ёфт',
      'en': 'Something changed in the chat',
    },
    'app.push_channel': {'ru': 'Сообщения', 'tg': 'Паёмҳо', 'en': 'Messages'},
    'app.push_channel_about': {
      'ru': 'Уведомления о новых сообщениях',
      'tg': 'Огоҳиномаҳо дар бораи паёмҳои нав',
      'en': 'Notifications about new messages',
    },

    // ---------------------------------------------------------------------
    // Errors: what happened and what to do. See l10n_problems.dart.
    // ---------------------------------------------------------------------
    'app.problem_unknown': {
      'ru': 'Что-то пошло не так. Попробуйте ещё раз.',
      'tg': 'Чизе нодуруст шуд. Аз нав кӯшиш кунед.',
      'en': 'Something went wrong. Try again.',
    },
    'app.problem_network': {
      'ru': 'Нет связи. Проверьте интернет и попробуйте ещё раз.',
      'tg': 'Алоқа нест. Интернетро санҷед ва аз нав кӯшиш кунед.',
      'en': 'No connection. Check your internet and try again.',
    },
    'app.problem_timeout': {
      'ru': 'Ответ идёт слишком долго. Проверьте связь и попробуйте ещё раз.',
      'tg': 'Ҷавоб хеле дер мекунад. Алоқаро санҷед ва аз нав кӯшиш кунед.',
      'en': 'The answer is taking too long. Check your connection and try again.',
    },
    'app.problem_bad_request': {
      'ru': 'Эти данные не приняты. Проверьте их и попробуйте ещё раз.',
      'tg': 'Ин маълумот қабул нашуд. Онро санҷед ва аз нав кӯшиш кунед.',
      'en': 'This was not accepted. Check what you entered and try again.',
    },
    'app.problem_bad_frame': {
      'ru': 'Это не отправилось. Попробуйте ещё раз или обновите Сакину.',
      'tg': 'Ин фиристода нашуд. Аз нав кӯшиш кунед ё Сакинаро навсозӣ кунед.',
      'en': 'That did not go through. Try again, or update Sakina.',
    },
    'app.problem_forbidden': {
      'ru': 'Сейчас это сделать нельзя. Попробуйте позже.',
      'tg': 'Ҳоло ин корро кардан намешавад. Баъдтар кӯшиш кунед.',
      'en': 'That cannot be done right now. Try again later.',
    },
    'app.problem_unblock_first': {
      'ru': 'Сначала разблокируйте этого человека.',
      'tg': 'Аввал манъи ин шахсро бардоред.',
      'en': 'Unblock this person first.',
    },
    'app.problem_not_found': {
      'ru': 'Ничего не нашлось. Проверьте и попробуйте ещё раз.',
      'tg': 'Чизе ёфт нашуд. Санҷед ва аз нав кӯшиш кунед.',
      'en': 'Nothing was found. Check it and try again.',
    },
    'app.problem_conflict': {
      'ru': 'За это время что-то изменилось. Попробуйте ещё раз.',
      'tg': 'Дар ин муддат чизе тағйир ёфт. Аз нав кӯшиш кунед.',
      'en': 'Something changed in the meantime. Try again.',
    },
    'app.problem_taken': {
      'ru': 'Это @имя уже занято. Выберите другое.',
      'tg': 'Ин @ном банд аст. Номи дигар интихоб кунед.',
      'en': 'This @name is taken. Choose another.',
    },
    'app.problem_name_refused': {
      'ru': 'Это имя использовать нельзя. Напишите другое.',
      'tg': 'Ин номро истифода бурдан мумкин нест. Номи дигар нависед.',
      'en': 'This name cannot be used. Write a different one.',
    },
    'app.problem_group_full': {
      'ru': 'В группе уже 1000 человек, это предел. Больше добавить нельзя.',
      'tg': 'Дар гурӯҳ аллакай 1000 нафар аст, ин ҳадди охирин аст. Дигар касе илова намешавад.',
      'en': 'The group already has 1000 people, the most it can hold.',
    },
    'app.problem_rate': {
      'ru': 'Слишком много попыток. Попробуйте позже.',
      'tg': 'Кӯшишҳо аз ҳад зиёд шуданд. Баъдтар кӯшиш кунед.',
      'en': 'Too many tries. Try again later.',
    },
    'app.problem_rate_wait': {
      'ru': 'Слишком часто. Попробуйте через {time}.',
      'tg': 'Зуд-зуд шуд. Баъди {time} кӯшиш кунед.',
      'en': 'Too often. Try again in {time}.',
    },
    'app.problem_new_people': {
      'ru': 'Столько новых людей сразу нельзя. Сейчас можно ещё: {left}. Больше — через {time}.',
      'tg': 'Ин қадар одами навро якбора илова кардан намешавад. Ҳоло боз {left} нафар мумкин. Зиёдтар баъди {time}.',
      'en': 'That is too many new people at once. You can still reach {left} now, and more in {time}.',
    },
    'app.problem_new_people_none': {
      'ru': 'Новых людей на сегодня больше нельзя. Попробуйте через {time}.',
      'tg': 'Имрӯз дигар ба одамони нав навиштан намешавад. Баъди {time} кӯшиш кунед.',
      'en': 'You cannot reach any more new people for now. Try again in {time}.',
    },
    'app.problem_too_large': {
      'ru': 'Слишком большой объём. Выберите что-нибудь поменьше.',
      'tg': 'Ҳаҷм хеле калон аст. Чизи хурдтарро интихоб кунед.',
      'en': 'That is too large. Choose something smaller.',
    },
    'app.problem_file_big': {
      'ru': 'Файл слишком большой. Выберите поменьше.',
      'tg': 'Файл хеле калон аст. Файли хурдтарро интихоб кунед.',
      'en': 'The file is too large. Choose a smaller one.',
    },
    'app.problem_too_late': {
      'ru': 'Прошло больше 48 часов, это сообщение уже нельзя изменить. Напишите новое.',
      'tg': 'Зиёда аз 48 соат гузашт, ин паёмро дигар тағйир додан мумкин нест. Паёми нав нависед.',
      'en': 'More than 48 hours have passed, so this message cannot be changed. Write a new one.',
    },
    'app.problem_code_required': {
      'ru': 'Нужен код из письма. Попросите его и введите.',
      'tg': 'Рамз аз нома лозим аст. Онро пурсед ва ворид кунед.',
      'en': 'A code from your email is needed. Ask for one and type it in.',
    },
    'app.problem_update': {
      'ru': 'Эта версия Сакины устарела. Обновите приложение, чаты останутся на месте.',
      'tg': 'Ин версияи Сакина кӯҳна шуд. Барномаро навсозӣ кунед, сӯҳбатҳо дар ҷояшон мемонанд.',
      'en': 'This version of Sakina is too old. Update the app; your chats stay where they are.',
    },
    'app.problem_internal': {
      'ru': 'На нашей стороне что-то сломалось. Попробуйте ещё раз через минуту.',
      'tg': 'Дар тарафи мо хатогӣ шуд. Баъди як дақиқа аз нав кӯшиш кунед.',
      'en': 'Something broke on our side. Try again in a minute.',
    },
    'app.problem_code_gone': {
      'ru': 'Этот код больше не подойдёт. Попросите новый.',
      'tg': 'Ин рамз дигар кор намекунад. Рамзи нав пурсед.',
      'en': 'This code no longer works. Ask for a new one.',
    },
    'app.problem_bad_answer': {
      'ru': 'Ответ сервера не читается. Попробуйте ещё раз или обновите Сакину.',
      'tg': 'Ҷавоби сервер хонда намешавад. Аз нав кӯшиш кунед ё Сакинаро навсозӣ кунед.',
      'en': 'The server’s answer could not be read. Try again, or update Sakina.',
    },
    'app.problem_upload': {
      'ru': 'Не удалось отправить. Проверьте связь и попробуйте ещё раз.',
      'tg': 'Фиристодан нашуд. Алоқаро санҷед ва аз нав кӯшиш кунед.',
      'en': 'That could not be sent. Check your connection and try again.',
    },
    'app.problem_download': {
      'ru': 'Не скачалось. Проверьте связь и попробуйте ещё раз.',
      'tg': 'Боргирӣ нашуд. Алоқаро санҷед ва аз нав кӯшиш кунед.',
      'en': 'The download did not finish. Check your connection and try again.',
    },

    'app.ended_you': {
      'ru': 'Вы вышли из аккаунта на этом телефоне.',
      'tg': 'Шумо дар ин телефон аз ҳисоб баромадед.',
      'en': 'You signed out on this phone.',
    },
    'app.ended_by_device': {
      'ru': 'Этот телефон отключили с устройства «{device}».',
      'tg': 'Ин телефонро аз дастгоҳи «{device}» аз ҳисоб бароварданд.',
      'en': 'This phone was signed out from “{device}”.',
    },
    'app.ended_by_other': {
      'ru': 'Этот телефон отключили с другого устройства.',
      'tg': 'Ин телефонро аз дастгоҳи дигар аз ҳисоб бароварданд.',
      'en': 'This phone was signed out from another device.',
    },
    'app.ended_when': {'ru': 'Это было {when}.', 'tg': 'Ин {when} буд.', 'en': 'That was {when}.'},
    'app.when_today': {'ru': 'сегодня в {time}', 'tg': 'имрӯз соати {time}', 'en': 'today at {time}'},
    'app.when_yesterday': {
      'ru': 'вчера в {time}',
      'tg': 'дирӯз соати {time}',
      'en': 'yesterday at {time}',
    },
    'app.when_date': {'ru': '{date} в {time}', 'tg': '{date}, соати {time}', 'en': '{date} at {time}'},

    // A length of time as it follows «через», «баъди», "in".
    'app.span.seconds.one': {'ru': '{n} секунду', 'tg': '{n} сония', 'en': '{n} second'},
    'app.span.seconds.few': {'ru': '{n} секунды', 'tg': '{n} сония', 'en': '{n} seconds'},
    'app.span.seconds.many': {'ru': '{n} секунд', 'tg': '{n} сония', 'en': '{n} seconds'},
    'app.span.minutes.one': {'ru': '{n} минуту', 'tg': '{n} дақиқа', 'en': '{n} minute'},
    'app.span.minutes.few': {'ru': '{n} минуты', 'tg': '{n} дақиқа', 'en': '{n} minutes'},
    'app.span.minutes.many': {'ru': '{n} минут', 'tg': '{n} дақиқа', 'en': '{n} minutes'},
    'app.span.hours.one': {'ru': '{n} час', 'tg': '{n} соат', 'en': '{n} hour'},
    'app.span.hours.few': {'ru': '{n} часа', 'tg': '{n} соат', 'en': '{n} hours'},
    'app.span.hours.many': {'ru': '{n} часов', 'tg': '{n} соат', 'en': '{n} hours'},
  };

  /// The sentence for [key] in the reader's language, with each `{place}` filled
  /// from [vars]. A key nobody has gives the key itself.
  String t(String key, [Map<String, Object> vars = const {}]) =>
      pick(_strings.containsKey(key) ? _strings : screenWords, key, vars);

  /// The sentence about [count] things: `<key>.one`, `.few` or `.many`, with
  /// `{n}` filled with the count.
  String n(String key, int count, [Map<String, Object> vars = const {}]) {
    final full = '$key.${_form(count)}';
    final table = _strings.containsKey(full) ? _strings : screenWords;
    if (!table.containsKey(full)) return key;
    return _fill(_sentence(table, full), {...vars, 'n': _number(count)}, full, const {'n'});
  }

  /// Like [t], from a table of one's own.
  String pick(
    Map<String, Map<String, String>> table,
    String key, [
    Map<String, Object> vars = const {},
  ]) {
    if (!table.containsKey(key)) return key;
    return _fill(_sentence(table, key), vars, key);
  }

  /// 'ru', 'tg' or 'en': the language the words are taken in.
  String get language => languageNames.containsKey(locale.languageCode)
      ? locale.languageCode
      : fallbackLanguage;

  /// A size of a file: '3,1 МБ', in English '3.1 MB'. The number and its unit
  /// are held together by a no-break space.
  String size(int bytes) {
    final units = language == 'en' ? const ['B', 'KB', 'MB', 'GB'] : const ['Б', 'КБ', 'МБ', 'ГБ'];
    final held = bytes < 0 ? 0 : bytes;
    if (held < 1024) return '$held\u00a0${units[0]}';

    var value = held / 1024;
    var unit = 1;
    // What would be written as 1024 of one unit is 1 of the next.
    while (unit < units.length - 1 && value >= 1023.5) {
      value /= 1024;
      unit += 1;
    }
    var number = unit == 1 || value >= 99.95
        ? value.round().toString()
        : value.toStringAsFixed(1);
    if (number.endsWith('.0')) number = number.substring(0, number.length - 2);
    if (language != 'en') number = number.replaceFirst('.', ',');
    return '$number\u00a0${units[unit]}';
  }

  String _sentence(Map<String, Map<String, String>> table, String key) =>
      table[key]![language] ?? table[key]![fallbackLanguage] ?? key;

  /// Which of the three forms a count takes. Russian has all three; in Tajik and
  /// English one is one and every other count reads the same.
  String _form(int count) {
    final c = count.abs();
    if (language != 'ru') return c == 1 ? 'one' : 'many';
    final last = c % 10;
    final two = c % 100;
    if (last == 1 && two != 11) return 'one';
    if (last >= 2 && last <= 4 && (two < 12 || two > 14)) return 'few';
    return 'many';
  }

  /// Thousands are held apart by a no-break space from 10 000.
  static String _number(int count) {
    final digits = count.abs().toString();
    final sign = count < 0 ? '-' : '';
    if (digits.length < 5) return '$sign$digits';
    final grouped = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => '\u00a0',
    );
    return '$sign$grouped';
  }

  static final _place = RegExp(r'\{([a-zA-Z_][a-zA-Z0-9_]*)\}');

  /// [sentence] with its places filled, in one pass, so that braces inside a
  /// value stay as they are. Debug builds assert that places and values match;
  /// see [fillPlaces] for what a release build shows.
  static String _fill(
    String sentence,
    Map<String, Object> vars,
    String key, [
    Set<String> optional = const {},
  ]) {
    assert(() {
      final places = {for (final match in _place.allMatches(sentence)) match[1]!};
      final missing = places.difference(vars.keys.toSet());
      final extra = vars.keys.toSet().difference(places).difference(optional);
      return missing.isEmpty && extra.isEmpty;
    }(), 'the places of "$key" and the values given do not match: ${vars.keys.toList()}');
    return fillPlaces(sentence, vars);
  }

  /// The filling itself. A place without a value reads as an ellipsis, and a
  /// value without a place is left out, so the line can still be read.
  @visibleForTesting
  static String fillPlaces(String sentence, Map<String, Object> vars) =>
      sentence.replaceAllMapped(_place, (match) => vars[match[1]]?.toString() ?? '…');
}

/// Flutter ships no Tajik locale.
///
/// `GlobalMaterialLocalizations` covers ~80 languages and `tg` is not one of
/// them, so declaring `Locale('tg')` as supported trips an assertion at startup
/// and, in release, leaves built-in widget strings ("Cancel", "Paste")
/// unlocalised.
///
/// These delegates claim `tg`. The words the app can show (the text menu, close,
/// back, search, and what a screen reader hears on a menu or a sheet) are
/// Tajik; the rest, the date picker among them, is served in Russian, the second
/// language of the audience. Contributing a Tajik ARB upstream to
/// flutter_localizations would replace all of this.
class _TajikMaterial extends MaterialLocalizationRu {
  _TajikMaterial()
      : super(
          fullYearFormat: intl.DateFormat.y('ru'),
          compactDateFormat: intl.DateFormat.yMd('ru'),
          shortDateFormat: intl.DateFormat.yMMMd('ru'),
          mediumDateFormat: intl.DateFormat.MMMEd('ru'),
          longDateFormat: intl.DateFormat.yMMMMEEEEd('ru'),
          yearMonthFormat: intl.DateFormat.yMMMM('ru'),
          shortMonthDayFormat: intl.DateFormat.MMMd('ru'),
          decimalFormat: intl.NumberFormat.decimalPattern('ru'),
          twoDigitZeroPaddedFormat: intl.NumberFormat('00', 'ru'),
        );

  @override
  String get copyButtonLabel => 'Нусха бардоштан';
  @override
  String get cutButtonLabel => 'Буридан';
  @override
  String get pasteButtonLabel => 'Гузоштан';
  @override
  String get selectAllButtonLabel => 'Ҳамаро интихоб кардан';
  @override
  String get lookUpButtonLabel => 'Маъно ҷустан';
  @override
  String get searchWebButtonLabel => 'Дар интернет ҷустан';
  @override
  String get shareButtonLabel => 'Мубодила кардан';
  @override
  String get scanTextButtonLabel => 'Матнро бо камера хондан';
  @override
  String get closeButtonLabel => 'Пӯшидан';
  @override
  String get closeButtonTooltip => 'Пӯшидан';
  @override
  String get backButtonTooltip => 'Бозгашт';
  @override
  String get cancelButtonLabel => 'Бекор кардан';
  @override
  String get okButtonLabel => 'Хуб';
  @override
  String get continueButtonLabel => 'Идома';
  @override
  String get deleteButtonTooltip => 'Нест кардан';
  @override
  String get clearButtonTooltip => 'Тоза кардан';
  @override
  String get moreButtonTooltip => 'Боз';
  @override
  String get showMenuTooltip => 'Кушодани меню';
  @override
  String get searchFieldLabel => 'Ҷустуҷӯ';
  @override
  String get modalBarrierDismissLabel => 'Пӯшидан';
  @override
  String get menuDismissLabel => 'Пӯшидани меню';
  @override
  String get popupMenuLabel => 'Меню';
  @override
  String get dialogLabel => 'Равзанаи муколама';
  @override
  String get alertDialogLabel => 'Огоҳӣ';
  @override
  String get scrimLabel => 'Парда';
  @override
  String get bottomSheetLabel => 'Равзанаи поён';
}

class _TajikCupertino extends CupertinoLocalizationRu {
  _TajikCupertino()
      : super(
          fullYearFormat: intl.DateFormat.y('ru'),
          dayFormat: intl.DateFormat.d('ru'),
          weekdayFormat: intl.DateFormat.E('ru'),
          mediumDateFormat: intl.DateFormat.MMMEd('ru'),
          singleDigitHourFormat: intl.DateFormat('HH', 'ru'),
          singleDigitMinuteFormat: intl.DateFormat.m('ru'),
          doubleDigitMinuteFormat: intl.DateFormat('mm', 'ru'),
          singleDigitSecondFormat: intl.DateFormat.s('ru'),
          decimalFormat: intl.NumberFormat.decimalPattern('ru'),
        );

  @override
  String get copyButtonLabel => 'Нусха бардоштан';
  @override
  String get cutButtonLabel => 'Буридан';
  @override
  String get pasteButtonLabel => 'Гузоштан';
  @override
  String get selectAllButtonLabel => 'Ҳамаро интихоб кардан';
  @override
  String get lookUpButtonLabel => 'Маъно ҷустан';
  @override
  String get searchWebButtonLabel => 'Дар интернет ҷустан';
  @override
  String get shareButtonLabel => 'Мубодила кардан';
  @override
  String get backButtonLabel => 'Бозгашт';
  @override
  String get cancelButtonLabel => 'Бекор кардан';
  @override
  String get clearButtonLabel => 'Тоза кардан';
  @override
  String get searchTextFieldPlaceholderLabel => 'Ҷустуҷӯ';
  @override
  String get modalBarrierDismissLabel => 'Пӯшидан';
  @override
  String get menuDismissLabel => 'Пӯшидани меню';
  @override
  String get alertDialogLabel => 'Огоҳӣ';
  @override
  String get noSpellCheckReplacementsLabel => 'Ивазкунӣ ёфт нашуд';
}

class _TajikWidgets extends WidgetsLocalizationRu {
  const _TajikWidgets();

  @override
  String get copyButtonLabel => 'Нусха бардоштан';
  @override
  String get cutButtonLabel => 'Буридан';
  @override
  String get pasteButtonLabel => 'Гузоштан';
  @override
  String get selectAllButtonLabel => 'Ҳамаро интихоб кардан';
  @override
  String get lookUpButtonLabel => 'Маъно ҷустан';
  @override
  String get searchWebButtonLabel => 'Дар интернет ҷустан';
  @override
  String get shareButtonLabel => 'Мубодила кардан';
}

class _TajikMaterialDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _TajikMaterialDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'tg';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      // Loading Russian first brings in the date data the formats need.
      GlobalMaterialLocalizations.delegate
          .load(const Locale('ru'))
          .then((_) => _TajikMaterial());

  @override
  bool shouldReload(_TajikMaterialDelegate old) => false;
}

class _TajikCupertinoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _TajikCupertinoDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'tg';

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate
          .load(const Locale('ru'))
          .then((_) => _TajikCupertino());

  @override
  bool shouldReload(_TajikCupertinoDelegate old) => false;
}

class _TajikWidgetsDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _TajikWidgetsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'tg';

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture<WidgetsLocalizations>(const _TajikWidgets());

  @override
  bool shouldReload(_TajikWidgetsDelegate old) => false;
}

/// Order matters: the Tajik delegates must come before the global ones so they
/// win for `tg` and defer for everything else.
const localizationDelegates = <LocalizationsDelegate<dynamic>>[
  _TajikMaterialDelegate(),
  _TajikCupertinoDelegate(),
  _TajikWidgetsDelegate(),
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];
