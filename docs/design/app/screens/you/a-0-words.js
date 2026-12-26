// You and settings, employee A: the words (first written as block A of
// you-brief.md; revised since by the copy review, so this file is the current one)
// and what A's screens share, on Sakina.youA.
(() => {
  const S = window.Sakina;
  const w = (ru, tg, en) => ({ ru, tg, en });
  S.strings({
  // pages; the rows on the profile use the same words
  'you.data': w('Мобильный интернет', 'Интернети мобилӣ', 'Mobile data'),
  'you.storage': w('Память телефона', 'Хотираи телефон', 'Phone storage'),
  'you.notifications': w('Уведомления', 'Огоҳиномаҳо', 'Notifications'),
  'you.privacy': w('Приватность', 'Махфият', 'Privacy'),
  'you.devices': w('Устройства', 'Дастгоҳҳо', 'Devices'),
  'you.appearance': w('Текст и тема', 'Матн ва намуд', 'Text and theme'),
  'you.language': w('Язык', 'Забон', 'Language'),
  'you.about': w('О Сакине', 'Дар бораи Сакина', 'About Sakina'),
  'you.sign_out': w('Выйти из аккаунта', 'Аз ҳисоб баромадан', 'Sign out'),
  'you.username': w('Имя пользователя', 'Номи корбарӣ', 'Username'),
  // values
  'you.used_of': w('{used} из {limit}\u00a0МБ', '{used} аз {limit}\u00a0МБ', '{used} of {limit}\u00a0MB'),
  'you.on': w('Включены', 'Фаъол', 'On'),
  'you.off': w('Выключены', 'Хомӯш', 'Off'),
  'you.none': w('Нет', 'Нест', 'None'),
  'you.save': w('Сохранить', 'Захира кардан', 'Save'),
  // profile
  'you.profile.qr': w('Показать мой QR-код', 'QR-коди маро нишон додан', 'Show my QR code'),
  'you.profile.edit': w('Изменить имя и фото', 'Ном ва аксро иваз кардан', 'Edit name and photo'),
  'you.profile.unnamed_sub': w('Так вас видят в чатах. Это начало вашей почты.', 'Дар сӯҳбатҳо шуморо ҳамин хел мебинанд. Ин оғози почтаи шумост.', 'This is how people see you in chats. It is the start of your email.'),
  'you.profile.no_handle': w('Придумайте @имя, чтобы вас нашли', '@ном интихоб кунед, то шуморо ёфта тавонанд', 'Choose an @name so people can find you'),
  'you.profile.add_name': w('Добавить имя', 'Ном навиштан', 'Add your name'),
  // edit
  'you.edit': w('Имя и фото', 'Ном ва акс', 'Name and photo'),
  'you.edit.pick': w('Выбрать фото', 'Акс гузоштан', 'Choose a photo'),
  'you.edit.another': w('Другое фото', 'Акси дигар', 'Another photo'),
  'you.edit.remove': w('Убрать фото', 'Аксро нест кардан', 'Remove photo'),
  'you.edit.name': w('Имя', 'Ном', 'Name'),
  'you.edit.name_error': w('Напишите имя. Хватит и одного слова.', 'Номатонро нависед. Як калима ҳам кифоя аст.', 'Write a name. One word is enough.'),
  'you.edit.about': w('О себе', 'Дар бораи худ', 'About you'),
  'you.edit.about_hint': w('Видно тем, кто откроет ваш профиль', 'Ҳар кӣ профили шуморо кушояд, мебинад', 'Shown to anyone who opens your profile'),
  'you.edit.email': w('Почта для входа', 'Почта барои даромадан', 'Email for signing in'),
  'you.edit.email_foot': w('На эту почту приходит код. Её видите только вы.', 'Рамз ба ҳамин почта меояд. Онро танҳо шумо мебинед.', 'Your code goes to this email. Only you can see it.'),
  'you.edit.saving': w('Сохраняем', 'Захира мешавад', 'Saving'),
  'you.edit.failed': w('Не сохранилось: нет связи. Нажмите ещё раз, когда она появится.', 'Захира нашуд: алоқа нест. Вақте пайдо шавад, аз нав пахш кунед.', 'Not saved: no connection. Press again when it is back.'),
  'you.edit.unsaved': w('Изменения не сохранены', 'Тағйирот захира нашуд', 'Changes not saved'),
  // username
  'you.username.rule': w('Латинские буквы, цифры и _, не короче 5 знаков', 'Ҳарфҳои лотинӣ, рақамҳо ва _, на камтар аз 5 аломат', 'Latin letters, digits and _, at least 5 characters'),
  'you.username.checking': w('Проверяем', 'Санҷида мешавад', 'Checking'),
  'you.username.free': w('@{name} свободно', '@{name} озод аст', '@{name} is free'),
  'you.username.taken': w('@{name} уже занято. Добавьте город или профессию, например {try}', '@{name} банд аст. Шаҳр ё касбатонро илова кунед, масалан {try}', '@{name} is taken. Add your town or trade, for example {try}'),
  'you.username.short': w('Коротко. Нужно не меньше 5 знаков.', 'Кӯтоҳ аст. На камтар аз 5 аломат лозим.', 'Too short. It needs at least 5 characters.'),
  'you.username.letters': w('Здесь подходят только латинские буквы, цифры и _', 'Дар ин ҷо танҳо ҳарфҳои лотинӣ, рақамҳо ва _ мешаванд', 'Only Latin letters, digits and _ work here'),
  'you.username.start': w('Начните с буквы', 'Аз ҳарф сар кунед', 'Start with a letter'),
  'you.username.empty': w('Без него вас не найдут в поиске', 'Бе он шуморо дар ҷустуҷӯ намеёбанд', 'Without one, people cannot find you in search'),
  'you.username.offline': w('Нет связи. Проверим, когда она появится.', 'Алоқа нест. Вақте пайдо шавад, месанҷем.', 'No connection. We will check when it is back.'),
  'you.username.foot': w('По нему вас находят, не зная почты. Если сменить, старое перестанет работать.', 'Бо он шуморо бе донистани почта меёбанд. Агар иваз кунед, номи пешина дигар кор намекунад.', 'People find you by it without knowing your email. If you change it, the old one stops working.'),
  'you.username.saved': w('Теперь вас находят по @{name}', 'Акнун шуморо бо @{name} меёбанд', 'People can now find you by @{name}'),
  // qr
  'you.qr': w('Мой QR-код', 'QR-коди ман', 'My QR code'),
  'you.qr.how': w('Наведите на код камеру другого телефона', 'Камераи телефони дигарро ба ин код рост кунед', 'Point another phone’s camera at this code'),
  'you.qr.share': w('Отправить ссылку', 'Пайвандро фиристодан', 'Send the link'),
  // appearance
  'you.size': w('Размер текста', 'Андозаи матн', 'Text size'),
  'you.size.smaller': w('Мельче', 'Хурдтар', 'Smaller'),
  'you.size.larger': w('Крупнее', 'Калонтар', 'Larger'),
  'you.size.step': w('{n} из 5', '{n} аз 5', '{n} of 5'),
  'you.theme': w('Тема', 'Намуд', 'Theme'),
  'you.theme.phone': w('Как на телефоне', 'Мисли телефон', 'Same as the phone'),
  'you.theme.night': w('Тёмная', 'Торик', 'Dark'),
  'you.theme.day': w('Светлая', 'Равшан', 'Light'),
  // sign out
  'you.out.title': w('Выйти на этом телефоне?', 'Дар ин телефон аз ҳисоб мебароед?', 'Sign out on this phone?'),
  'you.out.body': w('Чаты останутся в аккаунте, а {size} фото, видео, голосовых и файлов потом придётся скачать снова.', 'Сӯҳбатҳо дар ҳисоб мемонанд, аммо {size} акс, видео, овоз ва файлро баъд аз нав боргирӣ кардан лозим мешавад.', 'Your chats stay in your account, but {size} of photos, videos, voice messages and files will have to be downloaded again.'),
  'you.out.body_none': w('Чаты останутся в аккаунте.', 'Сӯҳбатҳо дар ҳисоб мемонанд.', 'Your chats stay in your account.'),
  'you.out.back': w('Чтобы вернуться, понадобится код из почты {email}.', 'Барои баргаштан рамз аз почтаи {email} лозим мешавад.', 'To come back you will need a code from {email}.'),
  'you.out.do': w('Выйти', 'Баромадан', 'Sign out'),
  'you.out.unsent_title': w('Не отправлено сообщений:\u00a0{n}', 'Паёмҳои нафиристода:\u00a0{n}', 'Messages not sent yet:\u00a0{n}'),
  'you.out.unsent_body': w('Кому: {chat}. Если выйти сейчас, неотправленное пропадёт.', 'Ба кӣ: {chat}. Агар ҳозир бароед, паёмҳои нафиристода гум мешаванд.', 'To: {chat}. If you sign out now, unsent messages are lost.'),
  'you.out.open': w('Открыть чат', 'Сӯҳбатро кушодан', 'Open the chat'),
  'you.out.anyway': w('Всё равно выйти', 'Ба ҳар ҳол баромадан', 'Sign out anyway'),
  // delete the account; the code step borrows arrival's words for a code
  'you.delete': w('Удалить аккаунт', 'Ҳисобро нест кардан', 'Delete account'),
  'you.delete.title': w('Удалить аккаунт?', 'Ҳисобро нест мекунед?', 'Delete your account?'),
  'you.delete.gone': w('Исчезнут ваше имя, фото, @имя и все ваши чаты. Вы выйдете на всех устройствах.', 'Ном, акс, @ном ва ҳамаи сӯҳбатҳоятон нест мешаванд. Шумо дар ҳамаи дастгоҳҳо аз ҳисоб мебароед.', 'Your name, photo, @name and all your chats disappear. You are signed out on every device.'),
  'you.delete.stays': w('Сообщения, которые вы отправили, останутся у людей и в группах.', 'Паёмҳое, ки фиристодаед, дар назди одамон ва дар гурӯҳҳо мемонанд.', 'Messages you have sent stay with people and in groups.'),
  'you.delete.channels': w('Ваши каналы исчезнут вместе с записями: {names}.', 'Каналҳоятон бо навиштаҳояшон нест мешаванд: {names}.', 'Your channels disappear with their posts: {names}.'),
  'you.delete.groups': w('Группы, где вы владелец, достанутся другому участнику: {names}.', 'Гурӯҳҳое, ки соҳибашон шумоед, ба иштирокчии дигар мегузаранд: {names}.', 'Groups you own pass to another member: {names}.'),
  'you.delete.never': w('Вернуть аккаунт будет нельзя.', 'Ҳисобро баргардондан мумкин намешавад.', 'The account cannot be brought back.'),
  'you.delete.last': w('Последний шаг: код из письма на {email}.', 'Қадами охирин: рамз аз нома ба {email}.', 'The last step is a code sent to {email}.'),
  'you.delete.send': w('Прислать код', 'Рамз гирифтан', 'Send the code'),
  'you.delete.sent': w('Отправили письмо на {email}.', 'Ба {email} нома фиристодем.', 'We sent an email to {email}.'),
  'you.delete.doing': w('Удаляем', 'Нест мекунем', 'Deleting'),
  'you.delete.offline': w('Нет связи. Удалить аккаунт можно, когда она появится.', 'Алоқа нест. Вақте пайдо шавад, ҳисобро нест кардан мумкин.', 'No connection. You can delete the account when it is back.'),
  'you.delete.done': w('Аккаунт удалён', 'Ҳисоб нест шуд', 'Account deleted'),
  });

  // what would be lost by signing out now, or by deleting the account
  const notSent = (m) => m.from === 'me' && !m.gone && ['sending', 'failed'].includes(m.state);

  S.youA = {
    /** A language is never translated, so these are not in the word table. */
    languages: { ru: 'Русский', tg: 'Тоҷикӣ', en: 'English' },
    /** The address they signed in with. */
    email: () => S.arrival?.email || 'nekruz@example.com',
    /** With no name, the server shows the start of the address. */
    emailName() { return this.email().split('@')[0]; },
    /** What would be lost by signing out now. */
    unsent() {
      const chats = [];
      let n = 0;
      for (const [id, list] of Object.entries(S.world.messages)) {
        const k = list.filter(notSent).length;
        if (k) { n += k; chats.push(id); }
      }
      return { n, chats };
    },
    /** They never left the phone, so they go with it. The chat then shows what was really sent. */
    dropUnsent() {
      for (const [id, list] of Object.entries(S.world.messages)) {
        list.forEach((m, i) => { if (notSent(m)) S.conversations.set(id, i, { gone: true }); });
      }
    },
    /** Is this screen still somewhere in the way back? */
    open(id) {
      return S.state.solo?.id === id || !!S.state.stacks[S.state.tab]?.some((e) => e.id === id);
    },
  };
})();
