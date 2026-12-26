// You and settings, employee A: the words (block A of you-brief.md, copied whole)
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
  'you.sign_out': w('Выйти из аккаунта', 'Баромадан аз ҳисоб', 'Sign out'),
  'you.username': w('Имя пользователя', 'Номи корбарӣ', 'Username'),
  // values
  'you.used_of': w('{used} из {limit}\u00a0МБ', '{used} аз {limit}\u00a0МБ', '{used} of {limit}\u00a0MB'),
  'you.on': w('Включены', 'Фаъол', 'On'),
  'you.off': w('Выключены', 'Хомӯш', 'Off'),
  'you.none': w('Нет', 'Нест', 'None'),
  'you.save': w('Сохранить', 'Нигоҳ доштан', 'Save'),
  // profile
  'you.profile.qr': w('Показать мой QR-код', 'QR-коди маро нишон додан', 'Show my QR code'),
  'you.profile.edit': w('Изменить имя и фото', 'Ном ва аксро иваз кардан', 'Edit name and photo'),
  'you.profile.unnamed': w('Без имени', 'Бе ном', 'No name'),
  'you.profile.unnamed_sub': w('Так вас видят в чатах', 'Дар сӯҳбатҳо шуморо ҳамин хел мебинанд', 'This is how people see you in chats'),
  'you.profile.add_name': w('Добавить имя', 'Навиштани ном', 'Add your name'),
  // edit
  'you.edit': w('Имя и фото', 'Ном ва акс', 'Name and photo'),
  'you.edit.pick': w('Выбрать фото', 'Интихоби акс', 'Choose a photo'),
  'you.edit.another': w('Другое фото', 'Акси дигар', 'Another photo'),
  'you.edit.remove': w('Убрать фото', 'Нест кардани акс', 'Remove photo'),
  'you.edit.name': w('Имя', 'Ном', 'Name'),
  'you.edit.name_error': w('Напишите имя. Хватит и одного слова.', 'Номатонро нависед. Як калима ҳам кифоя аст.', 'Write a name. One word is enough.'),
  'you.edit.about': w('О себе', 'Дар бораи худ', 'About you'),
  'you.edit.about_hint': w('Видно тем, кто откроет ваш профиль', 'Ҳар кӣ профили шуморо кушояд, мебинад', 'Shown to anyone who opens your profile'),
  'you.edit.email': w('Почта для входа', 'Почта барои даромадан', 'Email for signing in'),
  'you.edit.email_foot': w('На эту почту приходит код. Её видите только вы.', 'Рамз ба ҳамин почта меояд. Онро танҳо шумо мебинед.', 'Your code goes to this email. Only you can see it.'),
  'you.edit.saving': w('Сохраняется', 'Нигоҳ дошта мешавад', 'Saving'),
  'you.edit.failed': w('Не сохранилось: нет связи. Нажмите ещё раз, когда она появится.', 'Нигоҳ дошта нашуд: алоқа нест. Вақте пайдо шавад, бори дигар пахш кунед.', 'Not saved: no connection. Press again when it is back.'),
  'you.edit.unsaved': w('Изменения не сохранены', 'Тағйирот нигоҳ дошта нашуд', 'Changes not saved'),
  // username
  'you.username.rule': w('Латинские буквы, цифры и _, не короче 5 знаков', 'Ҳарфҳои лотинӣ, рақамҳо ва _, на камтар аз 5 аломат', 'Latin letters, digits and _, at least 5 characters'),
  'you.username.checking': w('Проверяем', 'Санҷида мешавад', 'Checking'),
  'you.username.free': w('@{name} свободно', '@{name} озод аст', '@{name} is free'),
  'you.username.taken': w('@{name} уже занято. Добавьте город или ремесло, например {try}', '@{name} банд аст. Шаҳр ё касбатонро илова кунед, масалан {try}', '@{name} is taken. Add your town or trade, for example {try}'),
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
  'you.qr.share': w('Отправить ссылку', 'Фиристодани пайванд', 'Send the link'),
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
  'you.out.body': w('Чаты останутся в аккаунте, а {size} фото, голосовых и файлов потом придётся скачать снова.', 'Сӯҳбатҳо дар ҳисоб мемонанд, аммо {size} аксу овоз ва файлро баъд аз нав боргирӣ кардан лозим мешавад.', 'Your chats stay in your account, but {size} of photos, voice messages and files will have to be downloaded again.'),
  'you.out.body_none': w('Чаты останутся в аккаунте.', 'Сӯҳбатҳо дар ҳисоб мемонанд.', 'Your chats stay in your account.'),
  'you.out.back': w('Чтобы вернуться, понадобится код из почты {email}.', 'Барои баргаштан рамз аз почтаи {email} лозим мешавад.', 'To come back you will need a code from {email}.'),
  'you.out.do': w('Выйти', 'Баромадан', 'Sign out'),
  'you.out.unsent_title': w('Не отправлено сообщений:\u00a0{n}', 'Паёмҳои нафиристода:\u00a0{n}', 'Messages not sent yet:\u00a0{n}'),
  'you.out.unsent_body': w('Они в чате «{chat}». Если выйти сейчас, они пропадут.', 'Онҳо дар сӯҳбати «{chat}» ҳастанд. Агар ҳозир бароед, гум мешаванд.', 'They are in “{chat}”. If you sign out now, they are lost.'),
  'you.out.open': w('Открыть чат', 'Кушодани сӯҳбат', 'Open the chat'),
  'you.out.anyway': w('Всё равно выйти', 'Ба ҳар ҳол баромадан', 'Sign out anyway'),
  });

  S.youA = {
    /** A language is never translated, so these are not in the word table. */
    languages: { ru: 'Русский', tg: 'Тоҷикӣ', en: 'English' },
    /** The circle. A photo chosen on you/edit lives for this visit only. */
    face(person, size) {
      return person.photo
        ? `<span class="av" style="--av:${size}px" aria-hidden="true"><img class="you-face" src="${S.esc(person.photo)}" alt=""></span>`
        : S.kit.avatar(person, { size });
    },
    /** What would be lost by signing out now. */
    unsent() {
      const chats = [];
      let n = 0;
      for (const [id, list] of Object.entries(S.world.messages)) {
        const k = list.filter((m) => m.from === 'me' && ['sending', 'failed'].includes(m.state)).length;
        if (k) { n += k; chats.push(id); }
      }
      return { n, chats };
    },
    /** Is this screen still somewhere in the way back? */
    open(id) {
      return S.state.solo?.id === id || !!S.state.stacks[S.state.tab]?.some((e) => e.id === id);
    },
  };
})();
