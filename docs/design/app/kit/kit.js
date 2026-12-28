/*
 * Sakina.kit: every function returns an HTML string unless noted. All have defaults.
 * Language, theme and platform come from Sakina.state. Text arguments are escaped;
 * `lead trail children foot header fab actions picture(string)` are HTML and are not.
 *
 * ACTIONS  go:'dept/screen' navigates; back:true, close:true, set:'theme=day' as in runtime.
 *   act:'name' MUST be bound in mount(): kit.on(el, { name(event, target) {} })
 *   (an unbound data-act logs console.error). Built in: toggle play download clear undo.
 *   Yours to bind: retry attach record send cancel-record cancel-reply reply cancel-upload, and your own.
 *
 * GESTURES  vertical scrolling is never taken. Under reduced motion they work, with no settle.
 *   page    dragged right it follows the finger, where the header has a back button; let go past a third
 *           of its width, or flicked, it goes back. A page whose header begins with a cross (choosing
 *           chats) gives a little and closes that. Text fields, the composer, an open row and [data-scroll-x]
 *           keep their own drag.
 *   sheet   pulled down by its head more than 80px, or flicked, it closes. The dark follows it.
 *   row     row({swipe}) follows the finger; let go past a third of the row and swipe.act fires,
 *           short of it the row springs back.
 *   bubble  works as soon as 'reply' is bound with kit.on on the page: counts at 48px, stops at 80,
 *           handler(event, target) reads target.dataset.msg. bubble({swipe:false}) turns one off.
 *
 * TEXT SIZE  set --ts on #phone, 1 to 1.5 (message text 16 to 24):
 *           document.getElementById('phone').style.setProperty('--ts', 1.5)
 *           Headers and tab labels stop growing earlier (1.2 to 1.25) so a title is never split.
 *           In your own CSS: min-height, never height, on anything with words.
 *
 * FRAME
 *  icon(name,{fill,size=24,label})            kit.icon('call',{size:16})
 *  iconButton({icon,label,go,act,back,close,fill,tone:'ink'|'mountain'|'ink-2'})
 *                                             kit.iconButton({icon:'search',label:c.t('kit.search'),act:'find'})
 *  page({header,children,foot,ground:'list'|'chat',fab})   return this from render()
 *                                             kit.page({header:kit.header({title:'…',back:true}),children})
 *                                             chat: newest sticks to the bottom; put kit.composer() in foot
 *  header({title,subtitle,back,actions:[{icon,label,go,act,only:'ios'}],large,lead,go})
 *                                             kit.header({back:true,lead:kit.avatar(p,{size:40}),title:p.name,go:'people/profile'})
 *                                             a banner goes after it: header: kit.header(…) + kit.banner()
 *  tabbar(c,active)                           runtime only; set `tab:'chats'` on the screen instead. The Chats number
 *                                             leaves out muted and archived chats, the first load and a new person.
 *  fab({icon:'edit',label,go,act})            Android only ('' on iOS: repeat it in header with only:'ios')
 *
 * PEOPLE AND TEXT
 *  avatar(entity,{size:48,photo})             kit.avatar(c.world.get('ocha'),{size:40})  // kind person|group|channel|saved, deleted:true
 *                                             photo: a URL, or {art:'non'|'lola'|'kuh'|'choynak'} for a drawing;
 *                                             entity.photo if not given; the letter shows if it cannot load
 *  identity({entity,title,sub,children})      top of a profile, group or channel page, under header({back:true}) with no title
 *                                             kit.identity({entity:p,sub:[p.handle&&'@'+p.handle,[kit.seen(p),kit.clock(p)].filter(Boolean).join(', ')]})
 *                                             picture 96, name as the page's h1, sub: a string or an array of lines
 *  glaze(id) -> name                          kit.glaze('ocha') // 'clay'
 *  seen(person) clock(person) -> text         subtitle: [kit.seen(p),kit.clock(p)].filter(Boolean).join(', ')
 *  when(v) size(s) -> text                    kit.when('mon')  kit.size('240 КБ')   (text, not escaped)
 *                                             units and decimals follow the language: '3,1 МБ', en '3.1 MB'
 *
 * LISTS
 *  row({lead,leadIcon,title,sub,who,pre:{icon,tone,label},meta,trail,go,act,unread,muted,pinned,strong=!!lead,disabled,danger,swipe,wrap})
 *                                             kit.row({lead:kit.avatar(p),title:p.name,sub:'…',meta:'12:41',trail:kit.badge(2),go:'conversations/chat',unread:true})
 *                                             lead + sub + meta is a chat row: picture 52 whatever size was asked, preview 16.
 *                                             tone: loss|mountain|ink-2|saffron|accent. A button in trail is kept outside the link.
 *                                             settings value: kit.row({title:'…',meta:'Русский',go:'…'})   (meta is 14 there, 12 on a chat row)
 *                                             wrap:true lets the line under the name take a second line instead of being cut
 *                                             From text size 1.3 (#phone[data-large]) a row with lead gives the name two
 *                                             lines; a chat row moves the time down to the message line, and the message
 *                                             takes a second line when fewer than two of its words would show.
 *                                             Calls and Explore (people/) are left out of the chat row's part: they
 *                                             already let the name and the line run, and keep the time where it was.
 *                                             leadIcon: a bare icon name, first level of settings only; ignored if lead is given.
 *                                             kit.row({leadIcon:'notifications',title:'…',go:'you/notifications'})
 *                                             swipe:{icon,label,act,id,open}: one action behind the row. open:true draws it revealed
 *                                             (a tap on the row then closes it). handler(event, target): target.dataset.id is swipe.id,
 *                                             target.closest('.swipe') is what to remove.
 *                                             kit.row({…,swipe:{icon:'archive',label:'…',act:'archive',id:'ocha'}})
 *  section({title,foot,children})             kit.section({title:'…',children:[row,row]})   (foot is HTML)
 *  switchRow({name,title,sub,on,set,disabled})   kit.switchRow({name:'wifi',title:'…',on:true})
 *  radioRow({name,value,title,sub,on,set})       kit.radioRow({name:'theme',value:'day',title:'…',on:c.theme==='day',set:'theme=day'})
 *  checkRow({name,value,lead,title,sub,on})      kit.checkRow({name:'add',value:'ocha',lead:kit.avatar(p),title:p.name})
 *     values persist in Sakina.prefs[name] (switch: bool, radio: value, check: {value:bool});
 *     document gets 'sakina:pref' with detail {name,value}. With set:, `on` decides.
 *  badge(count,{muted})                       kit.badge(14,{muted:true})
 *  skeleton({rows:7,kind:'chat'|'person'|'bubbles'})
 *
 * FORMS
 *  field({kind:'text'|'code'|'search'|'area',name,label,value,placeholder,hint,error,prefix,inputmode,autocomplete,maxlength,disabled})
 *                                             kit.field({kind:'code',label:'…',error:'…'})
 *  button({label,kind:'filled'|'plain'|'danger',go,act,set,back,close,disabled,busy,fit})
 *                                             kit.button({label:'…',kind:'filled',act:'next'})   busy: pass the busy label
 *
 * MESSAGES
 *  bubble({id,mine,chain:'only'|'first'|'mid'|'last',author,picture,reply:{author,text,icon,go},photo,voice,file,text,time,state,edited,offline,swipe})
 *                                             kit.bubble({mine:true,text:'…',time:'13:05',state:'read'})
 *                                             groups: pass author + picture (entity) on every message; chain decides what shows.
 *                                             state sending|sent (one tick)|read (two)|failed; failed adds act 'retry' (data-msg=id).
 *  chains(messages) -> ['only'|'first'|'mid'|'last']   one group = same `from`, each within 5 minutes of the one before ('HH:MM').
 *                                             Pass the whole thread, markers included; inside a group 2px, between groups 10px.
 *                                             const ch = kit.chains(list);  list.map((m,i) => kit.bubble({…,chain:ch[i]}))
 *  stamp({time,state,edited,offline})
 *  quote({author,text,icon,go,mine})
 *  photo({size,w,h,alt,state:'away'|'loading'|'here'|'failed'|'uploading',art:'non'|'map',video,seconds,done,offline,time,id,go,act})
 *                                             downloads by itself; with art, a photo not yet here shows its own softened preview under the size
 *                                             video:true + seconds: play mark, length, size. uploading: chip and cross as a download,
 *                                             '1,2 / 3,1 МБ' (done:'1,2', else half); offline: the whole size; the clock is the stamp's.
 *                                             The cross is act 'cancel-upload' (yours: stop, and remove target.closest('.msg')).
 *  voice({seconds,size,state:'away'|'loading'|'here'|'playing',played,progress,waveform,time,mine,id})    plays by itself
 *                                             waveform: the measured loudness, 0..31; without it, a line
 *  file({name,size,state:'away'|'loading'|'here'|'uploading',video,seconds,done,offline,time,mine,id,go,act})
 *                                             in a message a long name takes a second line; in a quote it is cut in the middle.
 *                                             video and uploading as for photo.
 *  dayLine('today'|'yesterday'|text)  unreadLine(text?)
 *  systemLine(text,{icon,tone,action:{icon:'call',label,go,act}})   something that happened in the chat, a call for one:
 *                                             kit.systemLine('Пропущенный звонок, 12:38',{icon:'call_missed',tone:'loss',action:{label:'…',go:ref}})
 *  composer({value,reply:{author,text},state:'idle'|'recording'|'closed',seconds,note})
 *                                             paperclip: inside the field on Android, left of it on iOS
 *
 * OVER THE PAGE   (screen kind:'sheet'|'dialog' with over:'dept/screen'; render returns the call)
 *  sheet({title,children,actions,close:true})    kit.sheet({title:'…',children:rows,actions:kit.button({label:'…'})})
 *  dialog({title,body,actions,children})         only for loss that cannot be undone; action first, cancel last
 *  menu({items:[{icon,label,act,go,danger}]})
 *  openMenu(anchor,items,onPick(act,item)) / closeMenu()      kit.on(el,{more(e,b){ kit.openMenu(b,items,(a)=>{}) }})
 *  snackbar({text,action})  static;  snack({text,undo})  live, 6 s, 10 s with undo; a finger or focus on it holds it:
 *                                             kit.snack({text:'…',undo:()=>{}})
 *                                             It takes its own room above the foot, so it covers nothing. It goes, undo
 *                                             unused, when the page changes or a sheet, dialog or menu opens. So navigate
 *                                             first (c.back(), c.closeOverlay()), then call snack.
 *
 * WAITING, NOTHING, OFFLINE
 *  empty({title,body,action:html|{label,go,act,kind}})     kit.empty({title:'…',body:'…',action:{label:'…',go:'…'}})
 *  banner({icon:'cloud_off',text,act,label})     mark({size:56})  (min 40)     working({label,size})
 *  light(el)   the one-time band, only when something became true
 *  on(el,handlers)
 */
(() => {
  const S = window.Sakina;
  const K = S.kit;
  const esc = S.esc;
  const t = S.t;
  S.prefs = S.prefs ?? {};

  /* ---- words ------------------------------------------------------------ */
  const w = (ru, tg, en) => ({ ru, tg, en });
  S.strings({
    'kit.tab.chats': w('Чаты', 'Сӯҳбатҳо', 'Chats'),
    'kit.tab.calls': w('Звонки', 'Зангҳо', 'Calls'),
    'kit.tab.explore': w('Обзор', 'Кашф', 'Explore'),
    'kit.tab.profile': w('Профиль', 'Профил', 'Profile'),
    'kit.unread_chats': w('Непрочитанных чатов: {n}', 'Сӯҳбатҳои нахонда: {n}', 'Unread chats: {n}'),
    'kit.back': w('Назад', 'Бозгашт', 'Back'),
    'kit.close': w('Закрыть', 'Пӯшидан', 'Close'),
    'kit.clear': w('Очистить', 'Тоза кардан', 'Clear'),
    'kit.cancel': w('Отмена', 'Бекор кардан', 'Cancel'),
    'kit.undo': w('Отменить', 'Бекор кардан', 'Undo'),
    'kit.retry': w('Повторить', 'Аз нав кӯшиш кардан', 'Try again'),
    'kit.search': w('Поиск', 'Ҷустуҷӯ', 'Search'),
    'kit.saved': w('Избранное', 'Захирашуда', 'Saved messages'),
    'kit.new_messages': w('Новые сообщения', 'Паёмҳои нав', 'New messages'),
    'kit.message': w('Сообщение', 'Паём', 'Message'),
    'kit.send': w('Отправить', 'Фиристодан', 'Send'),
    'kit.attach': w('Прикрепить', 'Замима кардан', 'Attach'),
    'kit.record': w('Записать голосовое', 'Паёми овозӣ сабт кардан', 'Record voice'),
    'kit.play': w('Слушать', 'Гӯш кардан', 'Play'),
    'kit.pause': w('Пауза', 'Таваққуф', 'Pause'),
    'kit.download': w('Скачать, {size}', 'Боргирӣ кардан, {size}', 'Download, {size}'),
    'kit.not_downloaded': w('Не скачано', 'Боргирӣ нашуд', 'Not downloaded'),
    'kit.not_sent': w('Не отправлено', 'Фиристода нашуд', 'Not sent'),
    'kit.tick.sending': w('Отправляется', 'Фиристода мешавад', 'Sending'),
    'kit.tick.sent': w('Отправлено', 'Фиристода шуд', 'Sent'),
    'kit.tick.read': w('Прочитано', 'Хонда шуд', 'Read'),
    // R14: the phone has no network at all, or it is our server that is silent (also when the phone is not sure).
    'kit.offline_since': w('Нет интернета. Обновлено\u00a0в\u00a0{time}', 'Интернет нест. Навсозии\u00a0охирин:\u00a0{time}', 'No internet. Updated\u00a0at\u00a0{time}'),
    'kit.server_since': w('Наш сервер не отвечает. Обновлено\u00a0в\u00a0{time}', 'Сервери мо ҷавоб намедиҳад. Навсозии\u00a0охирин:\u00a0{time}', 'Our server is not answering. Updated\u00a0at\u00a0{time}'),
    'kit.loading': w('Загрузка', 'Боркунӣ', 'Loading'),
    'kit.sample': w('Образец', 'Намуна', 'Sample'),
    'kit.there': w('там {time}', 'он ҷо {time}', '{time} there'),
    'kit.seen.online': w('в сети', 'дар шабака', 'online'),
    'kit.seen.min': w('в сети {n} мин назад', '{n} дақиқа пеш буд', 'last seen {n} min ago'),
    'kit.seen.hour': w('в сети {n} ч назад', '{n} соат пеш буд', 'last seen {n} h ago'),
    'kit.seen.yesterday': w('в сети вчера', 'дирӯз буд', 'last seen yesterday'),
    'kit.seen.week': w('в сети на этой неделе', 'ҳамин ҳафта буд', 'last seen this week'),
    'kit.today': w('Сегодня', 'Имрӯз', 'Today'),
    'kit.yesterday': w('вчера', 'дирӯз', 'yesterday'),
    'kit.mon': w('пн', 'дш', 'Mon'),
    'kit.tue': w('вт', 'сш', 'Tue'),
    'kit.wed': w('ср', 'чш', 'Wed'),
    'kit.thu': w('чт', 'пш', 'Thu'),
    'kit.fri': w('пт', 'ҷм', 'Fri'),
    'kit.sat': w('сб', 'шб', 'Sat'),
    'kit.sun': w('вс', 'яш', 'Sun'),
    // Added by the kit builder; not in the brief's table. For the copy desk.
    'kit.edited': w('изменено', 'таҳрир шуд', 'edited'),
    'kit.readonly': w('Писать могут только админы', 'Танҳо админҳо навишта метавонанд', 'Only admins can write here'),
    'kit.photo': w('Фото', 'Акс', 'Photo'),
    'kit.voice': w('Голосовое', 'Паёми овозӣ', 'Voice message'),
    'kit.file': w('Файл', 'Файл', 'File'),
    'kit.unheard': w('Не прослушано', 'Гӯш карда нашуд', 'Not played'),
    'kit.pinned': w('Закреплено', 'Часпондашуда', 'Pinned'),
    'kit.muted': w('Без звука', 'Бе садо', 'Muted'),
    'kit.reply': w('Ответить', 'Ҷавоб додан', 'Reply'),
    'kit.video': w('Видео', 'Видео', 'Video'),
    'kit.uploading': w('Отправляется, {size}', 'Фиристода мешавад, {size}', 'Sending, {size}'),
  });

  /* ---- small helpers ---------------------------------------------------- */
  const join = (x) => (Array.isArray(x) ? x.join('') : x ?? '');
  const cls = (...a) => a.filter(Boolean).join(' ');
  const has = (v) => v !== undefined && v !== null && v !== '';
  const str = (v, d) => (typeof v === 'string' ? v : d);
  const ios = () => S.state.platform === 'ios';
  const phone = () => document.getElementById('phone');
  const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const nav = ({ go, act, set, back, close } = {}) =>
    (go ? ` data-go="${esc(go)}"` : '') + (act ? ` data-act="${esc(act)}"` : '') + (set ? ` data-set="${esc(set)}"` : '') + (back ? ' data-back' : '') + (close ? ' data-close' : '');
  const el = (html) => { const tpl = document.createElement('template'); tpl.innerHTML = html.trim(); return tpl.content.firstElementChild; };
  let uid = 0;

  /* ---- frame ------------------------------------------------------------ */
  K.icon = (name, { fill = false, size = 24, label } = {}) => {
    const n = str(name, 'info');
    const d = (fill && S.icons[`${n}-fill`]) || S.icons[n];
    if (!d) S.missing.add(`icon:${n}${fill ? '-fill' : ''}`);
    return `<svg class="icon" width="${size}" height="${size}" viewBox="0 -960 960 960" fill="currentColor" ${label ? `role="img" aria-label="${esc(label)}"` : 'aria-hidden="true"'}><path d="${d ?? ''}"/></svg>`;
  };

  K.iconButton = ({ icon = 'close', label, go, act, back, close, fill, tone = 'ink' } = {}) =>
    `<button type="button" class="ib ${tone}" aria-label="${esc(label ?? t('kit.close'))}"${nav({ go, act, back, close })}>${K.icon(icon, { fill })}</button>`;

  K.header = ({ title = '', subtitle, back, actions = [], large, lead, go } = {}) => {
    const apple = ios();
    const backBtn = back ? K.iconButton({ icon: apple ? 'arrow_back_ios_new' : 'arrow_back', label: t('kit.back'), back: true }) : '';
    const acts = actions.filter((a) => a && (a.only !== 'ios' || apple)).map((a) => K.iconButton(a)).join('');
    const sub = has(subtitle) ? `<span class="${cls('t-sub hd-sub', lead && 'two')}">${esc(subtitle)}</span>` : '';
    let middle;
    if (lead) {
      // A person's name is their text: one line, and not an h1 that must never be cut.
      const inner = `${lead}<span class="hd-names"><span class="t-row one" role="heading" aria-level="1">${esc(title)}</span>${sub}</span>`;
      middle = go ? `<a class="hd-who" href="#${esc(go)}" data-go="${esc(go)}">${inner}</a>` : `<div class="hd-who">${inner}</div>`;
    } else {
      middle = `<div class="hd-title">${has(title) ? `<h1 class="${large ? 't-large' : 't-title'}">${esc(title)}</h1>` : ''}${sub}</div>`;
    }
    if (apple && !large && !lead) {
      return `<header class="hd centred"><div class="hd-side">${backBtn}</div>${middle}<div class="hd-side end">${acts}</div></header>`;
    }
    return `<header class="${cls('hd', large && 'large')}">${backBtn}${middle}${acts ? `<div class="hd-actions">${acts}</div>` : ''}</header>`;
  };

  K.page = ({ header = '', children = '', foot = '', ground = 'list', fab = '' } = {}) => {
    const body = ground === 'chat'
      ? `<main class="body chat"><div class="thread">${join(children)}</div></main>`
      : `<main class="${cls('body', fab && 'has-fab')}">${join(children)}</main>`;
    return `${join(header)}${body}${has(join(foot)) ? `<div class="foot">${join(foot)}</div>` : ''}${fab}`;
  };

  const TABS = [['chats', 'chat_bubble'], ['calls', 'call'], ['explore', 'explore'], ['profile', 'account_circle']];
  S.strings({
    'kit.missed_calls': w('Пропущенных звонков: {n}', 'Зангҳои беҷавоб: {n}', 'Missed calls: {n}'),
    'kit.unread': w('Непрочитанных: {n}', 'Нахонда: {n}', 'Unread: {n}'),
  });
  /** Missed calls nobody has looked at yet. Opening the list of calls is looking. */
  const missedCalls = (active) => {
    const missed = (S.people?.calls ?? []).filter((x) => x.kind === 'missed' && !x.seen);
    if (active !== 'calls') return missed.reduce((n, x) => n + (x.n ?? 1), 0);
    if (!S.state.solo) for (const x of missed) x.seen = true; // a gallery picture reads nothing
    return 0;
  };
  K.tabbar = (c, active) => {
    // Nothing to count while the list first loads, or for someone who has only just arrived.
    const none = c?.state === 'empty' || (active === 'chats' && c?.state === 'loading') || Array.isArray(S.arrival?.started);
    const waiting = none ? 0 : (S.world.chats ?? []).filter((x) => x.unread > 0 && !x.muted && !x.archived).length;
    // A closed section, looked at in the gallery, is drawn as it will be: with all four.
    const items = TABS.filter(([tab]) => S.open(tab) || !S.open(active)).map(([tab, icon]) => {
      const on = tab === active;
      const label = t(`kit.tab.${tab}`);
      const n = tab === 'chats' ? waiting : tab === 'calls' && !none ? missedCalls(active) : 0;
      const counted = tab === 'calls' ? 'kit.missed_calls' : 'kit.unread_chats';
      return `<button type="button" data-tab="${tab}"${on ? ' aria-current="page"' : ''}${n ? ` aria-label="${esc(`${label}. ${t(counted, { n })}`)}"` : ''}><span class="tab-ic">${K.icon(icon, { fill: on })}${K.badge(n)}</span><span class="t-tab">${esc(label)}</span></button>`;
    }).join('');
    return `<nav class="tabbar"${active ? '' : ' hidden'}>${items}</nav>`;
  };

  K.fab = ({ icon = 'edit', label, go, act } = {}) =>
    ios() ? '' : `<button type="button" class="fab" aria-label="${esc(label ?? t('kit.message'))}"${nav({ go, act })}>${K.icon(icon)}</button>`;

  /* ---- people ----------------------------------------------------------- */
  const GLAZES = ['cobalt', 'firuza', 'ochre', 'pomegranate', 'pistachio', 'clay'];
  // FNV-1a, 32 bit. The salt must never change after launch.
  K.glaze = (id) => {
    let h = 0x811c9dc5;
    for (const b of new TextEncoder().encode('427:' + str(id, ''))) { h ^= b; h = Math.imul(h, 0x01000193) >>> 0; }
    return GLAZES[(h >>> 8) % 6];
  };

  K.avatar = (entity, { size = 48, photo = entity?.photo } = {}) => {
    const e = entity ?? {};
    // The picture lies over the letter; one that cannot load is taken away and the letter is there.
    // photo: an address, or { art } for one of the drawings.
    const drawn = photo?.art && (photo.art === 'non' ? loaf : ART[photo.art]);
    const img = e.deleted ? '' : drawn ? drawn().replace('class="art"', 'class="av-photo"')
      : typeof photo === 'string' && photo ? `<img class="av-photo" src="${esc(photo)}" alt="" draggable="false">` : '';
    const box = `style="--av:${size}px" aria-hidden="true"`;
    const half = Math.round(size / 2);
    if (e.kind === 'saved') return `<span class="av saved" ${box}>${K.icon('bookmark', { fill: true, size: half })}</span>`;
    const name = String(e.name ?? '').trim();
    const room = e.kind === 'group' || e.kind === 'channel';
    if (e.deleted || !name) return `<span class="${cls('av gone', room && 'room')}" ${box}>${K.icon('person_off', { size: half })}${img}</span>`;
    const initial = (name.match(/\p{L}/u)?.[0] ?? [...name][0]).toLocaleUpperCase();
    return `<span class="${cls('av', K.glaze(e.id), room && 'room')}" ${box}>${esc(initial)}${img}</span>`;
  };

  K.identity = ({ entity, title, sub, children = '' } = {}) =>
    `<div class="identity">${K.avatar(entity, { size: 96 })}<div class="names"><h1 class="t-title">${esc(title ?? entity?.name ?? '')}</h1>${[sub].flat().filter(has).map((x) => `<span class="sub t-sub">${esc(x)}</span>`).join('')}${join(children)}</div></div>`;

  K.seen = (person) => {
    const v = person?.lastSeen;
    if (!v) return '';
    const m = /^(\d+)([mh])$/.exec(v);
    if (m) return t(m[2] === 'm' ? 'kit.seen.min' : 'kit.seen.hour', { n: m[1] });
    return ['online', 'yesterday', 'week'].includes(v) ? t(`kit.seen.${v}`) : '';
  };
  K.clock = (person) => {
    if (!person?.offset) return '';
    const [h, m] = String(S.world.now ?? '00:00').split(':').map(Number);
    const two = (n) => String(n).padStart(2, '0');
    // no-break spaces: on a narrow phone the line breaks before it, not inside it
    return t('kit.there', { time: `${two((((h + person.offset) % 24) + 24) % 24)}:${two(m)}` }).replaceAll(' ', '\u00a0');
  };
  const DAYS = ['today', 'yesterday', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  K.when = (v) => (DAYS.includes(v) ? t(`kit.${v}`) : str(v, ''));
  const UNITS = { 'Б': 'B', 'КБ': 'KB', 'МБ': 'MB', 'ГБ': 'GB' };
  K.size = (v) => {
    const en = S.state.lang === 'en';
    return str(v, '')
      // a decimal that belongs to a size, also the first one in '1,5 / 3,1 МБ'
      .replace(/(\d)[.,](?=\d+(?:\s*\/\s*\d+(?:[.,]\d+)?)?\s*(?:КБ|МБ|ГБ|Б)(?!\p{L}))/gu, `$1${en ? '.' : ','}`)
      .replace(/\s*(КБ|МБ|ГБ|Б)(?!\p{L})/gu, (_, u) => `\u00a0${en ? UNITS[u] : u}`);
  };

  /* ---- lists ------------------------------------------------------------ */
  const PRE_LABEL = { error: 'kit.not_sent', mic: 'kit.voice', photo: 'kit.photo', movie: 'kit.video', description: 'kit.file', check: 'kit.tick.sent', done_all: 'kit.tick.read', schedule: 'kit.tick.sending' };

  K.row = ({ lead = '', leadIcon, title = '', sub, who, pre, meta, trail = '', go, act, unread, muted, pinned, strong, disabled, danger, swipe, wrap } = {}) => {
    const bold = strong ?? !!lead;
    const link = !!go && !disabled;
    const oneLine = link && bold;
    const hasSub = has(sub) || has(who) || !!pre;
    const chat = !!lead && hasSub && has(meta);
    const interactive = /<(button|input|a|label|select)[\s>]/.test(trail);
    let preLabel = pre && (pre.label ?? (PRE_LABEL[pre.icon] ? t(PRE_LABEL[pre.icon]) : undefined));
    // A voice row would otherwise be read "Voice message, Voice message, 0:07".
    if (preLabel && String(sub ?? '').toLocaleLowerCase().startsWith(preLabel.toLocaleLowerCase())) preLabel = undefined;
    const ends = (pinned ? K.icon('keep', { fill: true, size: 16, label: t('kit.pinned') }).replace('class="icon"', 'class="icon pin"') : '') + (interactive && (go || act) ? '' : trail);
    const trailBox = ends ? `<span class="row-trail">${ends}</span>` : '';
    const text = `<span class="row-text"><span class="row-top"><span class="row-name"><span class="${cls('row-title', bold ? 't-row' : 't-body', oneLine && 'one')}">${esc(title)}</span>${muted ? K.icon('notifications_off', { size: 16, label: t('kit.muted') }) : ''}</span>${has(meta) ? `<span class="row-meta ${lead && hasSub ? 't-num' : 't-sub'}">${esc(meta)}</span>` : ''}${hasSub ? '' : trailBox}</span>${hasSub ? `<span class="row-bottom"><span class="row-pre">${pre ? K.icon(pre.icon, { size: 16, fill: pre.icon === 'error', label: preLabel }).replace('class="icon"', `class="icon ${esc(pre.tone ?? 'ink-2')}"`) : ''}<span class="${cls('row-sub', chat ? 't-body' : 't-sub', oneLine && (wrap ? 'two' : 'one'))}">${has(who) ? `<span class="who">${esc(who)}: </span>` : ''}${esc(sub ?? '')}</span></span>${trailBox}</span>` : ''}</span>`;
    const chevron = ios() && !bold && link && !trail && !danger ? K.icon('chevron_right', { size: 20 }).replace('class="icon"', 'class="icon row-chevron"') : '';
    const bare = !lead && leadIcon ? `<span class="row-icon">${K.icon(leadIcon)}</span>` : '';
    const inner = `${lead ? `<span class="row-lead">${lead}</span>` : bare}${text}${chevron}`;
    const classes = cls('row', lead && 'has-lead', bare && 'has-icon', hasSub ? 'has-sub' : 'one-line', chat && 'chat', unread && 'unread', danger && 'danger');
    const behind = (row) => (!swipe ? row : `<div class="${cls('swipe', swipe.open && 'open')}"><button type="button" class="swipe-action" data-act="${esc(swipe.act ?? 'swipe')}"${has(swipe.id) ? ` data-id="${esc(swipe.id)}"` : ''}>${K.icon(swipe.icon ?? 'archive')}<span class="t-tab">${esc(swipe.label ?? '')}</span></button>${row}</div>`);
    const off = disabled ? ' aria-disabled="true"' : '';
    if (interactive && (go || act) && !disabled) {
      const main = go ? `<a class="row-main" href="#${esc(go)}" data-go="${esc(go)}">${inner}</a>` : `<button type="button" class="row-main" data-act="${esc(act)}">${inner}</button>`;
      return behind(`<div class="${classes} split">${main}${trail}</div>`);
    }
    if (link) return behind(`<a class="${classes}" href="#${esc(go)}" data-go="${esc(go)}">${inner}</a>`);
    if (act && !disabled) return behind(`<button type="button" class="${classes}" data-act="${esc(act)}">${inner}</button>`);
    return behind(`<div class="${classes}"${off}>${inner}</div>`);
  };

  /* Large text, from 1.3 (R13). #phone carries the one mark, data-large, and kit.css reshapes the rows
     under it. Only one thing has to be measured: whether the time and the number leave two words of the
     message in sight. If they do not, the message takes a second line. */
  const LARGE = 1.3;
  const twoWordsShow = (sub) => {
    if (sub.scrollWidth <= sub.clientWidth) return true; // nothing is cut
    const walk = document.createTreeWalker(sub, NodeFilter.SHOW_TEXT);
    const nodes = []; // of the message itself: «Черновик:» or a name before it are not its words
    while (walk.nextNode()) if (!walk.currentNode.parentElement.closest('.who')) nodes.push(walk.currentNode);
    let end = /^\s*\S+(\s+\S+)?/.exec(nodes.map((n) => n.data).join(''))?.[0].length;
    if (!end) return true;
    const node = nodes.find((n) => (end <= n.length ? true : ((end -= n.length), false)));
    const range = document.createRange();
    range.setStart(sub, 0);
    range.setEnd(node, end);
    const box = sub.getBoundingClientRect();
    sub.style.textOverflow = 'clip'; // with the dots on, an iPhone gives the place of the dots, not of the words
    const { right } = range.getBoundingClientRect();
    sub.style.textOverflow = '';
    // the dots that stand for the rest take about one letter's height in width
    return right - box.left <= box.width - parseFloat(getComputedStyle(sub).fontSize);
  };
  // The size is read where it is written (you/appearance): asked of the browser, it would style everything first.
  const textSize = () => parseFloat(phone()?.style.getPropertyValue('--ts')) || 1;
  const fitRows = (box) => {
    const host = phone();
    if (!host) return;
    const large = textSize() >= LARGE;
    if (!large && !host.hasAttribute('data-large')) return; // below 1.3 nothing is touched
    host.toggleAttribute('data-large', large);
    // A page that waits (runtime.js) was fitted when it was made, and is made again for another size.
    const all = box instanceof Element ? box.querySelectorAll('.row.chat .row-sub') : host.querySelectorAll(':scope > :not(.ready) .row.chat .row-sub');
    for (const sub of all) {
      const row = sub.closest('.row-text');
      row.classList.remove('row-more');
      // a line that a screen already lets wrap is left alone
      if (!large || getComputedStyle(sub).whiteSpace !== 'nowrap' || twoWordsShow(sub)) continue;
      const end = [...row.querySelectorAll('.row-meta, .row-trail')].reduce((w, n) => w + n.getBoundingClientRect().width + 8, 0);
      row.style.setProperty('--end', `${Math.ceil(end)}px`);
      row.classList.add('row-more');
    }
  };
  // K.dress calls it before a list is put back where it was scrolled to: rows that grow later would move it.
  // Sheets, search results and the text size itself change without a paint.
  if (phone()) {
    let size = textSize();
    new MutationObserver((changes) => {
      if (changes.some((c) => c.type === 'childList' || c.target === phone())) fitRows();
      if (size !== textSize()) { size = textSize(); S.stale?.(); }
    }).observe(phone(), { subtree: true, childList: true, attributes: true, attributeFilter: ['style'] });
    new ResizeObserver(() => { fitRows(); S.stale?.(); }).observe(phone()); // a turned phone
  }
  document.fonts.addEventListener('loadingdone', () => fitRows()); // each weight comes when it is first needed

  K.section = ({ title, foot, children = '' } = {}) =>
    `<div class="group">${has(title) ? `<h2 class="group-title t-label">${esc(title)}</h2>` : ''}${join(children)}${has(foot) ? `<p class="group-foot t-sub">${join(foot)}</p>` : ''}</div>`;

  const controlRow = ({ lead = '', title = '', sub, disabled }, control) =>
    `<label class="${cls('row', lead && 'has-lead', has(sub) && 'has-sub')}"${disabled ? ' aria-disabled="true"' : ''}>${lead ? `<span class="row-lead">${lead}</span>` : ''}<span class="row-text"><span class="row-title t-body">${esc(title)}</span>${has(sub) ? `<span class="row-sub t-sub">${esc(sub)}</span>` : ''}</span>${control}</label>`;
  const attrs = (name, value, checked) => `${name ? ` name="${esc(name)}"` : ''}${has(value) ? ` value="${esc(value)}"` : ''}${checked ? ' checked' : ''}`;

  K.switchRow = (o = {}) => {
    const { name, on, set, disabled } = o;
    const checked = !set && name in S.prefs ? S.prefs[name] : !!on;
    return controlRow(o, `<input type="checkbox" role="switch" class="switch" data-pref="switch"${attrs(name, undefined, checked)}${disabled ? ' disabled' : ` data-act="toggle"${nav({ set })}`}>`);
  };
  K.radioRow = (o = {}) => {
    const { name, value, on, set, disabled } = o;
    const checked = !set && name in S.prefs ? S.prefs[name] === value : !!on;
    return controlRow(o, `<span class="mark-box"><input type="radio" class="radio" data-pref="radio"${attrs(name, value, checked)}${disabled ? ' disabled' : nav({ set })}>${K.icon('check')}</span>`);
  };
  K.checkRow = (o = {}) => {
    const { name, value, on, disabled } = o;
    const kept = has(value) ? S.prefs[name]?.[value] : S.prefs[name];
    return controlRow(o, `<span class="mark-box"><input type="checkbox" class="check" data-pref="check"${attrs(name, value, kept ?? !!on)}${disabled ? ' disabled' : ''}>${K.icon('check', { size: 20 })}</span>`);
  };

  K.badge = (count, { muted } = {}) => {
    const n = Number(count) || 0;
    // Spoken with what it counts; a bare "2" at the end of a row says nothing.
    return n > 0 ? `<span class="${cls('badge t-num', muted && 'muted')}" role="img" aria-label="${esc(t('kit.unread', { n }))}">${n > 999 ? '999+' : n}</span>` : '';
  };

  const TITLE_W = [52, 38, 61, 44, 57, 35, 48];
  const LINE_W = [78, 64, 84, 71, 58, 80, 66];
  K.skeleton = ({ rows = 7, kind = 'chat' } = {}) => {
    const items = Array.from({ length: rows }, (_, i) => (kind === 'bubbles'
      ? `<div class="${cls('sk-bubble', i % 3 === 2 && 'mine')}"><span class="sk" style="width:${LINE_W[i % 7] - 12}%;height:${i % 2 ? 36 : 58}px"></span></div>`
      : `<div class="${cls('sk-row', kind === 'person' && 'person')}"><span class="sk round"></span><span><span class="sk a" style="width:${TITLE_W[i % 7]}%"></span><span class="sk b" style="width:${LINE_W[i % 7]}%"></span></span></div>`)).join('');
    return `<div class="skeleton" role="status" aria-busy="true" aria-label="${esc(t('kit.loading'))}">${items}</div>`;
  };

  /* ---- forms ------------------------------------------------------------ */
  K.field = ({ kind = 'text', name, label, value = '', placeholder, hint, error, prefix, inputmode, autocomplete, maxlength, disabled } = {}) => {
    const id = `kf${++uid}`;
    const note = has(error) ? `<span class="field-error t-sub" id="${id}-n">${esc(error)}</span>` : has(hint) ? `<span class="field-hint t-sub" id="${id}-n">${esc(hint)}</span>` : '';
    const common = [
      `id="${id}"`,
      name ? `name="${esc(name)}"` : '',
      has(placeholder) ? `placeholder="${esc(placeholder)}"` : '',
      !has(label) || kind === 'search' ? `aria-label="${esc(label ?? placeholder ?? (kind === 'search' ? t('kit.search') : name ?? t('kit.message')))}"` : '',
      note ? `aria-describedby="${id}-n"` : '',
      has(error) ? 'aria-invalid="true"' : '',
      inputmode ? `inputmode="${esc(inputmode)}"` : '',
      autocomplete ? `autocomplete="${esc(autocomplete)}"` : '',
      maxlength ? `maxlength="${esc(maxlength)}"` : '',
      disabled ? 'disabled' : '',
    ].filter(Boolean).join(' ');
    if (kind === 'search') {
      return `<div class="field search"><div class="field-box">${K.icon('search')}<input class="t-body" type="search" ${common} value="${esc(value)}"><button type="button" class="ib mountain" data-act="clear" aria-label="${esc(t('kit.clear'))}"${has(value) ? '' : ' hidden'}>${K.icon('close')}</button></div></div>`;
    }
    const control = kind === 'area'
      ? `<textarea class="t-body" rows="3" ${common}>${esc(value)}</textarea>`
      : kind === 'code'
        ? `<input class="t-code" type="text" data-code ${common} inputmode="numeric" autocomplete="one-time-code" pattern="\\d{6}" maxlength="6" value="${esc(value)}">`
        : `<input class="t-body" type="text" ${common} value="${esc(value)}">`;
    return `<div class="${cls('field', kind === 'area' && 'area', has(error) && 'error')}">${has(label) ? `<label class="field-label t-label" for="${id}">${esc(label)}</label>` : ''}<div class="field-box">${has(prefix) ? `<span class="field-prefix t-body">${esc(prefix)}</span>` : ''}${control}</div>${note}</div>`;
  };

  K.button = ({ label, kind = 'plain', go, act, set, back, close, disabled, busy, fit } = {}) => {
    const how = disabled ? ' disabled' : busy ? ' aria-busy="true" aria-disabled="true"' : nav({ go, act, set, back, close });
    return `<button type="button" class="${cls('btn t-row', kind, fit && 'fit', busy && !disabled && 'busy')}"${how}><span>${esc(label ?? t('kit.retry'))}</span></button>`;
  };

  /* ---- messages --------------------------------------------------------- */
  const TICKS = { sending: ['schedule', 'kit.tick.sending'], sent: ['check', 'kit.tick.sent'], read: ['done_all', 'kit.tick.read'], failed: ['error', 'kit.not_sent'] };
  const stampBody = ({ time, state, edited }, spoken) => {
    const tick = TICKS[state];
    return `${edited ? `${esc(t('kit.edited'))} ` : ''}${esc(time ?? '')}${tick ? K.icon(tick[0], { size: 16, fill: state === 'failed', label: spoken ? t(tick[1]) : undefined }) : ''}`;
  };
  K.stamp = (o = {}) => `<span class="${cls('stamp t-num', o.state === 'sending' && !o.offline && 'pending')}">${stampBody(o, true)}</span>`;

  K.quote = ({ author = '', text = '', icon, go, mine } = {}) => {
    const tag = go ? 'a' : 'div';
    return `<${tag} class="${cls('quote', mine && 'mine')}"${go ? ` href="#${esc(go)}" data-go="${esc(go)}"` : ''}><span class="author t-label one">${esc(author)}</span><span class="quote-body t-sub">${icon ? K.icon(icon, { size: 16 }) : ''}${icon === 'description' && EXT.test(text) ? `<span class="fn">${fileName(text)}</span>` : `<span class="one">${esc(text)}</span>`}</span></${tag}>`;
  };

  /* downloads and playback keep their results across repaints */
  const got = new Set();
  const heard = new Set();
  const loads = new Map();
  const pack = (kind, o) => `data-kind="${kind}" data-o="${esc(JSON.stringify(o))}"`;

  const dots = (cx, cy, r, n, s, off = 0) => Array.from({ length: n }, (_, i) =>
    `<circle cx="${(cx + r * Math.cos(2 * Math.PI * i / n + off)).toFixed(1)}" cy="${(cy + r * Math.sin(2 * Math.PI * i / n + off)).toFixed(1)}" r="${s.toFixed(1)}"/>`).join('');
  const bread = (cx, cy, R, rim, face) =>
    `<circle cx="${cx}" cy="${cy}" r="${R}" fill="var(${rim})"/><circle cx="${cx}" cy="${cy}" r="${(R * 0.72).toFixed(1)}" fill="var(${face})"/>` +
    `<g fill="var(--pic-7)">${dots(cx, cy, 0, 1, R * 0.035)}${dots(cx, cy, R * 0.17, 6, R * 0.03)}${dots(cx, cy, R * 0.34, 12, R * 0.03, 0.13)}${dots(cx, cy, R * 0.56, 24, R * 0.024)}</g>`;
  const svgOpen = (box) => `<svg class="art" viewBox="0 0 ${box}" preserveAspectRatio="xMidYMid slice" aria-hidden="true">`;
  // Tulips, a ridge over a lake, a teapot and its bowl: square, few shapes, readable at 32px.
  const tulip = (x, y, size, tilt) => `<g transform="translate(${x} ${y}) rotate(${tilt}) scale(${size})"><path d="M0 0C-10 0-15-6-15-15C-15-22-13-27-11-30C-6-28-2-23 0-19C2-23 6-28 11-30C13-27 15-22 15-15C15-6 10 0 0 0Z" fill="var(--pic-red-deep)"/><path d="M0-33C-6-29-10.5-19-10-11C-9.5-4-5 0 0 0S9.5-4 10-11C10.5-19 6-29 0-33Z" fill="var(--pic-red)"/></g>`;
  const poplar = (x, y, h) => `<path d="M${x} ${y - h}C${x + 4.2} ${y - h * 0.7} ${x + 4.6} ${y - h * 0.25} ${x + 1} ${y}H${x - 1}C${x - 4.6} ${y - h * 0.25} ${x - 4.2} ${y - h * 0.7} ${x} ${y - h}Z"/>`;
  const petals = (x, y, r) => Array.from({ length: 5 }, (_, i) => `<circle cx="${(x + r * Math.cos((i * 2 / 5 - 0.5) * Math.PI)).toFixed(1)}" cy="${(y + r * Math.sin((i * 2 / 5 - 0.5) * Math.PI)).toFixed(1)}" r="${(r * 0.72).toFixed(1)}"/>`).join('');
  // Oche's avatar: one loaf on the cloth, its middle pressed flat and stamped.
  const loaf = () => `${svgOpen('100 100')}<rect width="100" height="100" fill="var(--pic-1)"/><path d="M0 72 100 46V100H0Z" fill="var(--pic-2)"/><circle cx="50" cy="51.5" r="40" fill="var(--pic-7)"/><circle cx="50" cy="49.5" r="39.5" fill="var(--pic-5)"/><circle cx="49.4" cy="48.4" r="36" fill="var(--pic-3)"/><circle cx="50" cy="50" r="25.6" fill="var(--pic-5)"/><circle cx="50.6" cy="51" r="23.6" fill="var(--pic-4)"/><g fill="var(--pic-7)">${dots(50.6, 51, 0, 1, 2.6)}${dots(50.6, 51, 7.2, 6, 1.8)}${dots(50.6, 51, 16.4, 14, 1.8, 0.2)}</g></svg>`;
  const ART = {
    lola: () => `${svgOpen('100 100')}<rect width="100" height="100" fill="var(--pic-2)"/><g fill="none" stroke="var(--pic-leaf-deep)" stroke-width="3.6" stroke-linecap="round"><path d="M50 104C49 84 50 66 50 50M47 104C42 86 32 76 27 64M54 104C60 86 69 74 73 62"/></g><path d="M50 104C28 100 14 84 11 58C30 66 46 80 50 104Z" fill="var(--pic-leaf)"/><path d="M50 104C70 101 86 87 91 63C72 70 56 83 50 104Z" fill="var(--pic-leaf-deep)"/>${tulip(27, 66, 0.95, -17)}${tulip(73, 63, 0.98, 16)}${tulip(50, 52, 1.22, 0)}</svg>`,
    kuh: () => `${svgOpen('100 100')}<rect width="100" height="100" fill="var(--pic-sky)"/><path d="M0 46 18 28 25 35 33 30 56 72H0Z" fill="var(--pic-rock-far)"/><path d="M14 72 61 22 108 72Z" fill="var(--pic-rock)"/><path d="M61 22 108 72H68L73 56 64 46Z" fill="var(--pic-rock-deep)"/><path d="M18 28 11 35 16 34 19 38 23 33 25 35ZM61 22 47 37 53 36 56 43 61 37 67 43 69 35 74 36Z" fill="var(--pic-snow)"/><path d="M0 71H100V100H0Z" fill="var(--pic-lake)"/><path d="M28 71 61 100 96 71Z" fill="var(--pic-lake-deep)"/><path d="M0 68C18 66 32 72 52 70S82 66 100 68V73H0Z" fill="var(--pic-leaf)"/><g fill="var(--pic-leaf-deep)">${poplar(20, 71, 25)}${poplar(28.5, 72, 18)}${poplar(12.5, 72, 16)}</g></svg>`,
    choynak: () => `${svgOpen('100 100')}<rect width="100" height="100" fill="var(--pic-4)"/><path d="M0 76H100V100H0Z" fill="var(--pic-red-deep)"/><path d="M28 52C22 40 8 42 9 55C10 66 20 70 30 68" fill="none" stroke="var(--pic-cobalt)" stroke-width="5.5" stroke-linecap="round"/><path d="M61 62C70 60 70 46 80 38L87 41C79 48 80 66 64 75ZM45 36C62 36 70 46 70 58S62 76 56 78H34C28 76 20 70 20 58S28 36 45 36ZM31 38C33 29 57 29 59 38Z" fill="var(--pic-cobalt)"/><circle cx="45" cy="26.5" r="4.6" fill="var(--pic-cobalt)"/><path d="M33 77H57L59 83H31Z" fill="var(--pic-cobalt-deep)"/><path d="M31 38.5H59" stroke="var(--pic-3)" stroke-width="2.6" stroke-linecap="round"/><g fill="var(--pic-porcelain)">${petals(44, 57, 7)}<path d="M62 70H92C92 80 86 85 82 86H72C68 85 62 80 62 70Z"/></g><circle cx="44" cy="57" r="4.3" fill="var(--pic-3)"/><path d="M71 85H83V88H71Z" fill="var(--pic-cobalt)"/><path d="M63.5 75H90.5" stroke="var(--pic-cobalt)" stroke-width="3"/><ellipse cx="77" cy="70" rx="15" ry="3.2" fill="var(--pic-porcelain)"/><ellipse cx="77" cy="70" rx="12" ry="2" fill="var(--pic-5)"/></svg>`,
    non: () => `${svgOpen('240 180')}<rect width="240" height="180" fill="var(--pic-1)"/><path d="M0 132 240 96V182H0Z" fill="var(--pic-2)"/>${bread(200, 48, 58, '--pic-5', '--pic-6')}${bread(94, 98, 72, '--pic-3', '--pic-4')}</svg>`,
    map: () => `${svgOpen('320 180')}<rect width="320" height="180" fill="var(--pic-land)"/><path d="M-10 150C60 118 110 176 190 140S290 96 340 112V190H-10Z" fill="var(--pic-water)"/><g fill="none" stroke="var(--pic-road)" stroke-linecap="round"><path d="M-10 62 330 30" stroke-width="13"/><path d="M52-10 74 132M128-10 146 140M206-10 220 128M274-10 286 96M-10 104 330 72" stroke-width="7"/></g><path d="M133 48 211 40 220 128" fill="none" stroke="var(--pic-mark)" stroke-width="7" stroke-linecap="round"/></svg>`,
  };

  // '1,2 / 3,1 МБ'. The prototype has no network, so without `done` it is always half way.
  const part = ({ size, done }) => {
    const [num, unit] = String(size).split(/\s+/);
    const half = (Number(num.replace(',', '.')) || 0) / 2;
    return K.size(`${done ?? (/[.,]/.test(num) ? half.toFixed(1) : Math.round(half))} / ${num} ${unit ?? ''}`.trim());
  };

  K.photo = (opts = {}) => {
    const o = { size: '240 КБ', w: 4, h: 3, state: 'away', ...opts };
    const alt = o.alt ?? t('kit.photo');
    o.key = o.key ?? o.id ?? `p|${o.art ?? ''}|${o.alt ?? ''}|${o.size}|${o.w}x${o.h}`;
    if (o.state === 'away' && got.has(o.key)) o.state = 'here';
    const ratio = Math.min(16 / 9, Math.max(3 / 4, o.w / o.h));
    const frame = `class="photo ${o.state}" style="aspect-ratio:${ratio.toFixed(4)}" ${pack('photo', o)}`;
    const big = K.size(o.size);
    const art = ART[o.art];
    const length = o.video && has(o.seconds) ? mmss(o.seconds) : '';
    // A video keeps its play mark and length in a corner in every state; a failed one keeps its size there too.
    const badge = (size) => (o.video ? `<span class="chip length t-num">${K.icon('play_arrow', { fill: true, size: 16 })}${esc([length, size].filter(Boolean).join(', '))}</span>` : '');
    const named = o.video ? [t('kit.video'), length].filter(Boolean).join(' ') : '';
    const about = (label) => (named ? `${named}. ${label}` : label);
    const stamp = () => (o.time ? `<span class="chip time t-num">${K.stamp({ time: o.time, state: o.tick, edited: o.edited, offline: o.offline })}</span>` : '');
    // Not here yet: its own tiny preview, softened, with the words on a chip. No preview, plain tile.
    const tile = (icon, words, label, extra = '') => {
      const inside = `${K.icon(icon, { size: 22, fill: icon === 'error' })}<span class="photo-size t-row">${esc(words)}</span>`;
      return `<button type="button" ${art ? frame.replace('class="photo ', 'class="photo preview ') : frame} data-act="download" aria-label="${esc(about(label))}"${extra}>${art ? `${art()}<span class="chip get">${inside}</span>` : inside}${badge(icon === 'error' ? big : '')}</button>`;
    };
    if (o.state === 'away') return tile('arrow_downward', big, t('kit.download', { size: big }));
    if (o.state === 'failed') return tile('error', t('kit.not_downloaded'), `${t('kit.not_downloaded')}. ${t('kit.retry')}`);
    if (o.state === 'loading') {
      const words = part(o);
      return tile('close', words, `${t('kit.cancel')}. ${words}`, ' aria-busy="true"');
    }
    const picture = art ? `${art()}<span class="chip sample t-num">${esc(t('kit.sample'))}</span>` : `${K.icon(o.video ? 'movie' : 'photo')}<span class="photo-alt t-sub">${esc(o.alt ?? (named || alt))}</span>`;
    // Going out: my own picture, clear, under the same chip and cross as a download. Only the chip stops it.
    if (o.state === 'uploading') {
      const words = o.offline ? big : part(o);
      return `<div ${o.offline ? frame.replace('class="photo ', 'class="photo offline ') : frame} role="group" aria-label="${esc(o.alt ?? (named || alt))}">${picture}<button type="button" class="chip get" data-act="cancel-upload" aria-label="${esc(`${t('kit.cancel')}. ${t('kit.uploading', { size: words })}`)}">${K.icon('close', { size: 22 })}<span class="photo-size t-row">${esc(words)}</span></button>${badge('')}${stamp()}</div>`;
    }
    const tag = o.go || o.act ? 'button' : 'div';
    const said = o.alt ? about(o.alt) : named || alt;
    const role = tag === 'button' ? `type="button"${nav({ go: o.go, act: o.act })} aria-label="${esc(said)}"` : `role="img" aria-label="${esc(said)}"`;
    const play = o.video && art ? `<span class="play">${K.icon('play_arrow', { fill: true, size: 32 })}</span>` : '';
    return `<${tag} ${frame} ${role}>${picture}${play}${badge('')}${stamp()}</${tag}>`;
  };

  const mmss = (s) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
  const tail = (o) => (o.time ? K.stamp({ time: o.time, state: o.tick, edited: o.edited, offline: o.offline }) : '');

  /* A voice message with measured loudness (0..31, up to 128 of them) is drawn as 40 bars, 2px and 2px between.
     Without them it stays a line: nothing is drawn that nobody measured. */
  const BARS = 40;
  const wave = (values) => `<svg width="${BARS * 4 - 2}" height="20" viewBox="0 0 ${BARS * 4 - 2} 20">${Array.from({ length: BARS }, (_, i) => {
    const from = Math.floor((i * values.length) / BARS);
    const loud = Math.max(...values.slice(from, Math.max(from + 1, Math.floor(((i + 1) * values.length) / BARS))));
    const h = 3 + Math.round((Math.min(31, Math.max(0, loud)) / 31) * 17);
    return `<rect x="${i * 4}" y="${(20 - h) / 2}" width="2" height="${h}" rx="1"/>`;
  }).join('')}</svg>`;

  K.voice = (opts = {}) => {
    const o = { seconds: 0, size: '', progress: 0, ...opts };
    o.key = o.key ?? o.id ?? `v|${o.seconds}|${o.size}|${o.time ?? ''}|${o.mine ? 1 : 0}`;
    o.state = o.state ?? (o.mine || o.played ? 'here' : 'away');
    if (o.state === 'away' && got.has(o.key)) o.state = 'here';
    const unheard = o.state !== 'playing' && !heard.has(o.key) && (o.played === false || (o.played === undefined && !o.mine));
    const playing = o.state === 'playing';
    const away = o.state === 'away' || o.state === 'loading';
    const facts = [mmss(o.seconds), away && o.size ? K.size(o.size) : ''].filter(Boolean).join(', ');
    const bars = o.waveform?.length ? wave(o.waveform) : '';
    return `<div class="voice" ${pack('voice', o)}><button type="button" class="${cls('ctl', o.state === 'loading' && 'loading')}" data-act="play" aria-label="${esc(t(playing ? 'kit.pause' : 'kit.play'))}"${o.state === 'loading' ? ' aria-busy="true"' : ''}>${K.icon(playing ? 'pause' : 'play_arrow', { fill: true })}</button><span class="voice-body"><span class="${cls('track', bars && 'wave')}" aria-hidden="true">${bars}<i style="width:${Math.round(Math.min(1, o.progress) * 100)}%">${bars}</i></span><span class="meta t-num"><span>${esc(facts)}</span>${unheard ? `<span class="dot" role="img" aria-label="${esc(t('kit.unheard'))}"></span>` : ''}${tail(o)}</span></span></div>`;
  };

  /* A file name on one line: the start gives way, the last letters and the extension never do. */
  const EXT = /\.[\p{L}\p{N}]{1,8}$/u;
  const fileName = (name) => {
    const ext = EXT.exec(name)?.[0] ?? '';
    const stem = [...name.slice(0, name.length - ext.length)];
    const cut = Math.max(0, stem.length - 3);
    return `<span class="fn-head">${esc(stem.slice(0, cut).join(''))}</span><span class="fn-tail">${esc(stem.slice(cut).join('') + ext)}</span>`;
  };
  /* In a file message the name wraps instead, and the extension stays in one piece. */
  const wrapName = (name) => {
    const ext = EXT.exec(name)?.[0] ?? '';
    return `${esc(name.slice(0, name.length - ext.length))}${ext ? `<wbr><span class="file-ext">${esc(ext)}</span>` : ''}`;
  };
  K.file = (opts = {}) => {
    const o = { name: t(opts.video ? 'kit.video' : 'kit.file'), size: '', state: 'away', ...opts };
    o.key = o.key ?? o.id ?? `f|${o.name}|${o.size}`;
    if (o.state === 'away' && got.has(o.key)) o.state = 'here';
    const icon = o.video ? 'play_arrow' : /\.(mp3|m4a|ogg|opus|wav|aac)$/i.test(o.name) ? 'audio_file' : 'description';
    const mark = () => K.icon(icon, { fill: !!o.video });
    let ctl;
    if (o.state === 'away') ctl = `<button type="button" class="ctl" data-act="download" aria-label="${esc(t('kit.download', { size: K.size(o.size) }))}">${K.icon('arrow_downward')}</button>`;
    else if (o.state === 'loading') ctl = `<button type="button" class="ctl loading" data-act="download" aria-busy="true" aria-label="${esc(t('kit.cancel'))}">${K.icon('close')}</button>`;
    else if (o.state === 'uploading') ctl = `<button type="button" class="${cls('ctl', !o.offline && 'loading')}" data-act="cancel-upload"${o.offline ? '' : ' aria-busy="true"'} aria-label="${esc(`${t('kit.cancel')}. ${t('kit.uploading', { size: o.offline ? K.size(o.size) : part(o) })}`)}">${K.icon('close')}</button>`;
    else if (o.go || o.act) ctl = `<button type="button" class="ctl" aria-label="${esc(o.name)}"${nav({ go: o.go, act: o.act })}>${mark()}</button>`;
    else ctl = `<span class="ctl">${mark()}</span>`;
    const size = o.state === 'here' ? '' : o.state === 'uploading' && !o.offline ? part(o) : K.size(o.size);
    const facts = [o.video && has(o.seconds) ? mmss(o.seconds) : '', size].filter(Boolean).join(', ');
    // The clock of the stamp says that it waits; without a stamp it stands beside the size.
    const waiting = o.state === 'uploading' && o.offline && !o.time ? K.icon('schedule', { size: 16 }) : '';
    return `<div class="file" ${pack('file', o)}>${ctl}<span class="file-body"><span class="file-name t-body" title="${esc(o.name)}">${wrapName(o.name)}</span>${facts || o.time ? `<span class="meta t-num"><span>${esc(facts)}</span>${waiting}${tail(o)}</span>` : ''}</span></div>`;
  };

  K.bubble = ({ id, mine = false, chain = 'only', author, picture, reply, photo, voice, file, text, time, state, edited, offline, swipe } = {}) => {
    const first = chain === 'only' || chain === 'first';
    const last = chain === 'only' || chain === 'last';
    const column = !mine && !!(picture || author);
    const pic = column && last && picture ? (typeof picture === 'string' ? picture : K.avatar(picture, { size: 32 })) : '';
    const caption = has(text);
    const meta = { time, state: mine ? state : undefined, edited, offline };
    const inside = { mine, tick: meta.state, edited, offline, time: caption ? undefined : time };
    let media = '';
    if (photo) {
      const shown = typeof photo === 'string' ? photo : K.photo({ key: id ? `p|${id}` : undefined, ...photo, ...inside });
      // Time sits on the picture once it is here; until then, on its own line under the tile.
      const onPicture = shown.includes('chip time');
      media = shown + (!caption && time && !onPicture ? `<div class="stamp-line">${K.stamp(meta)}</div>` : '');
    } else if (voice) media = typeof voice === 'string' ? voice : K.voice({ key: id ? `v|${id}` : undefined, ...voice, ...inside });
    else if (file) media = typeof file === 'string' ? file : K.file({ key: id ? `f|${id}` : undefined, ...file, ...inside });
    const body = caption
      ? `<div class="text t-body">${esc(text)}${time ? `<span class="stamp ghost" aria-hidden="true">${stampBody(meta)}</span>` : ''}</div>${time ? K.stamp(meta) : ''}`
      : media ? '' : K.stamp(meta);
    const name = typeof author === 'object' && author ? author.name : author;
    const bubble = `<div class="${cls('bubble', mine ? 'mine' : 'theirs', photo && 'media', !photo && (voice || file) && 'audio')}">${!mine && first && name ? `<span class="author t-label">${esc(name)}</span>` : ''}${reply ? K.quote({ ...reply, mine }) : ''}${media}${body}</div>`;
    const retry = mine && state === 'failed'
      ? `<button type="button" class="retry t-sub" data-act="retry" data-msg="${esc(id ?? '')}"><span class="loss-ink">${esc(t('kit.not_sent'))}.</span><b>${esc(t('kit.retry'))}</b></button>` : '';
    return `<div class="msg ${mine ? 'mine' : 'theirs'} ${chain}" data-msg="${esc(id ?? '')}"${swipe === false ? ' data-still' : ''}>${column ? `<span class="msg-pic">${pic}</span>` : ''}<div class="msg-col">${bubble}${retry}</div></div>`;
  };

  const minutes = (v) => { const [h, m] = String(v ?? '').split(':').map(Number); return h * 60 + m; };
  K.chains = (list = []) => {
    const joined = (a, b) => !!a?.from && a.from === b?.from && Math.abs(minutes(b.time) - minutes(a.time)) <= 5;
    return list.map((m, i) => {
      const up = joined(list[i - 1], m);
      const down = joined(m, list[i + 1]);
      return up ? (down ? 'mid' : 'last') : down ? 'first' : 'only';
    });
  };

  const cap = (s) => s.charAt(0).toLocaleUpperCase() + s.slice(1);
  K.dayLine = (v) => `<div class="day t-num">${esc(cap(K.when(str(v, 'today'))))}</div>`;
  K.unreadLine = (text) => `<div class="unread-line t-label">${esc(str(text, t('kit.new_messages')))}</div>`;
  K.systemLine = (text, { icon, tone = 'ink-2', action } = {}) => (!icon && !action
    ? `<div class="system t-sub">${esc(str(text, ''))}</div>`
    : `<div class="${cls('system t-sub has-mark', action && 'has-action')}">${icon ? K.icon(icon, { size: 16 }).replace('class="icon"', `class="icon ${esc(tone)}"`) : ''}<span>${esc(str(text, ''))}</span>${action ? K.iconButton({ icon: 'call', ...action }) : ''}</div>`);

  K.composer = ({ value = '', reply, state = 'idle', seconds = 0, note } = {}) => {
    if (state === 'closed') return `<div class="composer"><p class="composer-note t-sub">${esc(note ?? t('kit.readonly'))}</p></div>`;
    const send = (hidden) => `<button type="button" class="send" data-act="send" aria-label="${esc(t('kit.send'))}"${hidden ? ' hidden' : ''}>${K.icon('send', { fill: true })}</button>`;
    if (state === 'recording') {
      return `<div class="composer"><div class="composer-row"><div class="rec" role="timer" aria-live="off" aria-label="${esc(t('kit.record'))}"><span class="rec-mic">${K.icon('mic', { fill: true })}</span><span class="t-row" style="font-variant-numeric:tabular-nums">${mmss(seconds)}</span></div><button type="button" class="textbtn t-row" data-act="cancel-record">${esc(t('kit.cancel'))}</button>${send(false)}</div></div>`;
    }
    const full = String(value).trim() !== '';
    const above = reply ? `<div class="composer-reply">${K.quote(reply)}${K.iconButton({ icon: 'close', label: t('kit.close'), act: 'cancel-reply', tone: 'mountain' })}</div>` : '';
    const clip = K.iconButton({ icon: 'attach_file', label: t('kit.attach'), act: 'attach', tone: 'ink-2' });
    const area = `<textarea class="t-body" rows="1" placeholder="${esc(t('kit.message'))}" aria-label="${esc(t('kit.message'))}">${esc(value)}</textarea>`;
    const middle = ios() ? `${clip}<div class="field-box">${area}</div>` : `<div class="field-box">${area}${clip}</div>`;
    return `<div class="composer">${above}<div class="composer-row">${middle}<button type="button" class="ib ink-2" data-act="record" aria-label="${esc(t('kit.record'))}"${full ? ' hidden' : ''}>${K.icon('mic')}</button>${send(!full)}</div></div>`;
  };

  /* ---- over the page ---------------------------------------------------- */
  K.sheet = ({ title = '', children = '', actions = '', close = true } = {}) =>
    `<div class="sheet-head"><h2 class="t-title">${esc(title)}</h2>${close ? K.iconButton({ icon: 'close', label: t('kit.close'), close: true }) : ''}</div><div class="sheet-body">${join(children)}</div>${has(join(actions)) ? `<div class="sheet-actions">${join(actions)}</div>` : ''}`;

  K.dialog = ({ title = '', body, actions, children = '' } = {}) =>
    `<h2 class="t-title">${esc(title)}</h2>${has(body) ? `<p class="dialog-body t-body">${esc(body)}</p>` : ''}${join(children)}<div class="dialog-actions">${has(join(actions)) ? join(actions) : K.button({ label: t('kit.cancel'), close: true })}</div>`;

  const ordered = (items) => [...items].sort((a, b) => !!a.danger - !!b.danger);
  K.menu = ({ items = [{ icon: 'close', label: t('kit.close'), act: 'menu-close' }] } = {}) =>
    `<div class="menu" role="menu">${ordered(items).map((i) => `<button type="button" role="menuitem" class="${cls('menu-item t-body', i.danger && 'danger')}"${i.go ? nav({ go: i.go }) : nav({ act: i.act })}>${i.icon ? K.icon(i.icon) : ''}<span>${esc(i.label ?? '')}</span></button>`).join('')}</div>`;

  let open = null;
  K.closeMenu = () => {
    if (!open) return;
    const { layer, anchor, before, off } = open;
    open = null;
    off();
    const inside = layer.contains(document.activeElement);
    layer.remove();
    const to = [before, anchor].find((n) => n?.isConnected && n !== document.body);
    if (inside && to) to.focus({ preventScroll: true });
  };
  K.openMenu = (anchor, items = [], onPick) => {
    K.closeMenu();
    dropSnack();
    const host = phone();
    if (!host) return;
    const list = ordered(items.map((i) => (i.go || i.act ? i : { ...i, act: 'menu' })));
    const layer = el(`<div class="menu-layer">${K.menu({ items: list })}</div>`);
    const before = document.activeElement;
    host.append(layer);
    const box = layer.firstElementChild;
    const p = host.getBoundingClientRect();
    const a = anchor?.getBoundingClientRect() ?? { left: p.right - 56, right: p.right - 8, top: p.top + 8, bottom: p.top + 56 };
    const clamp = (v, max) => Math.max(8, Math.min(v, max));
    const left = (a.left + a.right) / 2 > p.left + p.width / 2 ? a.right - p.left - box.offsetWidth : a.left - p.left;
    let top = a.bottom - p.top;
    if (top + box.offsetHeight > p.height - 8) top = a.top - p.top - box.offsetHeight;
    box.style.left = `${clamp(left, p.width - box.offsetWidth - 8)}px`;
    box.style.top = `${clamp(top, p.height - box.offsetHeight - 8)}px`;
    const rows = [...box.querySelectorAll('.menu-item')];
    layer.addEventListener('click', (e) => {
      const hit = e.target.closest('.menu-item');
      if (!hit) { e.stopPropagation(); if (e.target === layer) K.closeMenu(); return; }
      const item = list[rows.indexOf(hit)];
      if (item.go) setTimeout(K.closeMenu); else { e.stopPropagation(); K.closeMenu(); }
      onPick?.(item.act, item, e);
    });
    const key = (e) => {
      if (e.key === 'Escape') { e.preventDefault(); e.stopImmediatePropagation(); K.closeMenu(); }
      else if (e.key === 'Tab') { e.preventDefault(); K.closeMenu(); }
      else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
        e.preventDefault();
        const i = rows.indexOf(document.activeElement);
        rows[(i + (e.key === 'ArrowDown' ? 1 : rows.length - 1) + (i < 0 && e.key === 'ArrowUp' ? 1 : 0)) % rows.length]?.focus();
      }
    };
    const scrolled = (e) => { if (!layer.contains(e.target)) K.closeMenu(); };
    document.addEventListener('keydown', key, true);
    // Scroll events from the paint that just happened arrive a frame late; ignore those.
    let live = true;
    requestAnimationFrame(() => requestAnimationFrame(() => { if (live) document.addEventListener('scroll', scrolled, true); }));
    open = { layer, anchor, before, off: () => { live = false; document.removeEventListener('keydown', key, true); document.removeEventListener('scroll', scrolled, true); } };
    rows[0]?.focus({ preventScroll: true });
  };

  K.snackbar = ({ text, action } = {}) =>
    `<div class="snack" role="status"><span class="snack-text t-body">${esc(text ?? t('kit.not_sent'))}</span>${action ? `<button type="button" class="t-row" data-act="undo">${esc(action)}</button>` : ''}</div>`;

  /* A snack never lies on anything: kit.css gives it --snack-room above the foot, or under the body. */
  let snacking = null;
  let front = null; // the stack entry of the page in front; a repaint keeps it, moving replaces it
  const dropSnack = () => {
    if (!snacking) return;
    clearTimeout(snacking.timer);
    snacking.watch.disconnect();
    snacking.host.remove();
    delete phone().dataset.snack;
    snacking = null;
  };
  const placeSnack = () => {
    const root = phone();
    if (!snacking || !root) return;
    const { host, watch } = snacking;
    if (!host.isConnected) { dropSnack(); return; }
    const page = root.querySelector(':scope > .page:not(.leaving)');
    const thread = page?.querySelector(':scope > .body.chat');
    const atEnd = !!thread && thread.scrollHeight - thread.scrollTop - thread.clientHeight < 8;
    // Said from inside a sheet or dialog: at the top, on the scrim, away from its buttons.
    const over = !!root.querySelector(':scope > .overlay');
    host.classList.toggle('over', over);
    root.dataset.snack = over ? 'over' : 'under'; // for kit.css, which gives it room
    const room = over ? 0 : host.offsetHeight + 16;
    root.style.setProperty('--snack-room', `${room}px`);
    const foot = page?.querySelector(':scope > .foot');
    const tabs = root.dataset.tabbar === 'on' ? root.querySelector(':scope > .tabbar') : null;
    const under = tabs?.offsetHeight ?? 0;
    host.style.top = over ? 'calc(var(--inset-top) + 8px)' : 'auto';
    host.style.bottom = over ? 'auto' : foot ? `${under + foot.offsetHeight - room + 8}px` : tabs ? `${under + 8}px` : 'calc(var(--inset-bottom) + 8px)';
    if (atEnd) thread.scrollTop = thread.scrollHeight;
    // The composer grows and the foot changes under it.
    if (foot && foot !== snacking.foot) { snacking.foot = foot; watch.observe(foot); }
  };
  K.snack = ({ text, undo, action } = {}) => {
    dropSnack();
    const host = el(`<div class="snack-host">${K.snackbar({ text, action: undo ? action ?? t('kit.undo') : undefined })}</div>`);
    phone().append(host);
    const live = (snacking = { host, undo, at: front, watch: new ResizeObserver(placeSnack), timer: 0 });
    // With something to undo there is more to read and decide, and a finger or focus on it stops the clock.
    let down = false;
    const stop = () => clearTimeout(live.timer);
    const run = (focused = host.contains(document.activeElement)) => {
      stop();
      if (snacking === live && !down && !focused) live.timer = setTimeout(dropSnack, undo ? 10000 : 6000);
    };
    host.addEventListener('pointerdown', () => { down = true; stop(); });
    for (const type of ['pointerup', 'pointercancel', 'pointerleave']) host.addEventListener(type, () => { if (down) { down = false; run(); } });
    host.addEventListener('focusin', stop);
    host.addEventListener('focusout', (e) => run(host.contains(e.relatedTarget)));
    run();
    placeSnack();
    snacking.watch.observe(host);
  };
  // A sheet or a dialog opened: the word goes, and what it offered to undo stays done.
  document.addEventListener('covered', dropSnack);

  /* ---- waiting, nothing, offline ---------------------------------------- */
  K.empty = ({ title = '', body = '', action } = {}) => {
    const act = !action ? '' : typeof action === 'string' ? action : K.button({ ...action, fit: true });
    return `<div class="empty"><h2 class="t-title">${esc(title)}</h2>${has(body) ? `<p class="t-body">${esc(body)}</p>` : ''}${act ? `<div class="empty-action">${act}</div>` : ''}</div>`;
  };

  K.banner = ({ icon = 'cloud_off', text, act, label } = {}) =>
    `<div class="banner" role="status">${K.icon(icon, { size: 20 })}<span class="t-sub">${esc(text ?? t('kit.offline_since', { time: '12:58' }))}</span>${act ? `<button type="button" class="t-label" data-act="${esc(act)}">${esc(label ?? t('kit.retry'))}</button>` : ''}</div>`;

  K.mark = ({ size = 56 } = {}) => {
    if (size < 40) { console.warn(`Sakina: the mark is never drawn under 40px (asked for ${size})`); size = 40; }
    // Black is above and white below: at night the ink is the lower half. The edge
    // between them is an S. A second band of ink waits above, for when it pours.
    const line = (y, back) => back
      ? `V${y + 28.5}H40.5a10.75 10.75 0 0 0 0 21.5H59.5a10.75 10.75 0 0 1 0 21.5H0`
      : `V${y + 71.5}H59.5a10.75 10.75 0 0 0 0 -21.5H40.5a10.75 10.75 0 0 1 0 -21.5H100`;
    const ink = (y) => `M0 ${y + 171.5 - 100}${line(y - 100)}${line(y, true)}Z`;
    return `<svg class="sakina-mark" width="${size}" height="${size}" viewBox="0 0 100 100" aria-hidden="true" fill="currentColor"><g class="mark-ink"><path class="mark-day" d="${ink(0)}${ink(-200)}"/><path class="mark-night" d="${ink(100)}${ink(-100)}"/></g><rect x="2.5" y="2.5" width="95" height="95" rx="19.5" fill="none" stroke="currentColor" stroke-width="5"/></svg>`;
  };
  K.working = ({ label, size = 56 } = {}) =>
    `<div class="working" role="status">${K.mark({ size })}<span class="t-sub">${esc(label ?? t('kit.loading'))}</span></div>`;

  K.light = (target) => {
    if (!target?.isConnected || reduced()) return;
    if (getComputedStyle(target).position === 'static') target.style.position = 'relative';
    const band = el('<span class="tob" aria-hidden="true"><i></i></span>');
    target.append(band);
    band.firstChild.addEventListener('animationend', () => band.remove());
    setTimeout(() => band.remove(), 800);
  };

  /* ---- behaviour -------------------------------------------------------- */
  const bound = new WeakMap(); // element -> names given to kit.on there
  K.on = (scope, handlers = {}) => {
    if (scope) bound.set(scope, new Set([...(bound.get(scope) ?? []), ...Object.keys(handlers)]));
    scope?.addEventListener('click', (e) => {
      const hit = e.target.closest('[data-act]');
      if (!hit || !scope.contains(hit) || !Object.hasOwn(handlers, hit.dataset.act)) return;
      e.stopPropagation();
      if (hit.tagName !== 'INPUT') e.preventDefault();
      handlers[hit.dataset.act](e, hit);
    });
  };

  const RENDER = { photo: K.photo, voice: K.voice, file: K.file };
  const unpack = (node) => ({ box: node, kind: node.dataset.kind, o: JSON.parse(node.dataset.o) });
  const redraw = (box, kind, o) => {
    const next = el(RENDER[kind](o));
    const focused = box === document.activeElement || box.contains(document.activeElement);
    box.replaceWith(next);
    if (focused) (next.matches('button') ? next : next.querySelector('button'))?.focus({ preventScroll: true });
    return next;
  };

  // Stand-in for the network: the prototype has no server.
  const fetchInto = (box, kind, o, then) => {
    let live = redraw(box, kind, { ...o, state: 'loading' });
    loads.set(o.key, setTimeout(() => {
      loads.delete(o.key);
      got.add(o.key);
      if (!live.isConnected) return;
      live = redraw(live, kind, { ...o, state: 'here' });
      K.light(live);
      then?.(live);
    }, 1200));
  };

  let player = null;
  const stop = (next = 'here') => {
    if (!player) return;
    const { box, o, timer } = player;
    clearInterval(timer);
    player = null;
    if (box.isConnected) redraw(box, 'voice', { ...o, state: next, progress: o.progress });
  };
  const start = (box, o) => {
    stop();
    const live = redraw(box, 'voice', { ...o, state: 'playing' });
    const run = { box: live, o: { ...o, progress: o.progress >= 1 ? 0 : o.progress ?? 0 } };
    const from = performance.now() - run.o.progress * (o.seconds || 1) * 1000;
    run.timer = setInterval(() => {
      if (!run.box.isConnected) { clearInterval(run.timer); if (player === run) player = null; return; }
      run.o.progress = Math.min(1, (performance.now() - from) / ((o.seconds || 1) * 1000));
      run.box.querySelector('.track > i').style.width = `${run.o.progress * 100}%`;
      if (run.o.progress >= 1) { run.o.progress = 0; stop(); }
    }, 100);
    player = run;
  };

  const builtin = {
    toggle() {}, // the input does it; 'change' below stores it
    download(e, hit) {
      const { box, kind, o } = unpack(hit.closest('[data-o]'));
      if (o.state === 'loading') { clearTimeout(loads.get(o.key)); loads.delete(o.key); redraw(box, kind, { ...o, state: 'away' }); return; }
      fetchInto(box, kind, o);
    },
    play(e, hit) {
      const { box, o } = unpack(hit.closest('[data-o]'));
      heard.add(o.key);
      if (player?.box === box) { stop('here'); return; }
      if (o.state === 'playing') { redraw(box, 'voice', { ...o, state: 'here' }); return; }
      if (o.state === 'loading') return;
      if (o.state === 'away') fetchInto(box, 'voice', o, (live) => start(live, { ...o, state: 'here' }));
      else start(box, o);
    },
    clear(e, hit) {
      const input = hit.closest('.field')?.querySelector('input, textarea');
      if (!input) return;
      input.value = '';
      input.dispatchEvent(new Event('input', { bubbles: true }));
      input.focus();
    },
    undo(e, hit) {
      if (snacking?.host.contains(hit)) {
        const { undo } = snacking;
        dropSnack();
        undo?.();
        const page = phone().querySelector(':scope > .page:not(.leaving)');
        if (document.activeElement === document.body) { page.tabIndex = -1; page.focus({ preventScroll: true }); } // the button is gone
      }
      else hit.closest('.snack')?.remove();
    },
  };

  document.addEventListener('click', (e) => {
    const hit = e.target.closest?.('[data-act]');
    if (!hit || !phone()?.contains(hit)) return;
    const act = hit.dataset.act;
    if (Object.hasOwn(builtin, act)) builtin[act](e, hit);
    else console.error(`Sakina: nobody handles data-act="${act}"; bind it with kit.on(el, { '${act}'() {} })`);
  });

  document.addEventListener('error', (e) => { if (e.target.matches?.('.av > .av-photo')) e.target.remove(); }, true);

  document.addEventListener('change', (e) => {
    const input = e.target;
    const type = input.dataset?.pref;
    const name = input.name;
    if (!type || !name) return;
    const value = input.getAttribute('value');
    if (type === 'radio') S.prefs[name] = value;
    else if (type === 'check' && value !== null) S.prefs[name] = { ...S.prefs[name], [value]: input.checked };
    else S.prefs[name] = input.checked;
    document.dispatchEvent(new CustomEvent('sakina:pref', { detail: { name, value: S.prefs[name] } }));
  });

  // CSS holds the one-line and five-line heights, both following --ts.
  // Measuring makes the field one line for a moment and lets the chat slide, so its place is put back.
  const grow = (area) => {
    if (!area.value) { area.style.height = ''; return; } // one line, as it was before anybody wrote: nothing to measure
    const body = area.closest('.page')?.querySelector(':scope > .body.chat');
    const place = body?.scrollTop;
    const newest = !!body && body.scrollHeight - place - body.clientHeight < 2;
    area.style.height = '';
    area.style.height = `${area.scrollHeight}px`;
    if (body) body.scrollTop = newest ? body.scrollHeight : place;
  };
  document.addEventListener('input', (e) => {
    const input = e.target;
    const composer = input.closest?.('.composer');
    if (composer && input.tagName === 'TEXTAREA') {
      grow(input);
      const full = input.value.trim() !== '';
      const mic = composer.querySelector('[data-act=record]');
      const send = composer.querySelector('[data-act=send]');
      if (mic) mic.hidden = full;
      if (send) send.hidden = !full;
    }
    const clear = input.closest?.('.field.search')?.querySelector('[data-act=clear]');
    if (clear) clear.hidden = !input.value;
    if (input.dataset && 'code' in input.dataset) {
      const digits = input.value.replace(/\D/g, '').slice(0, 6);
      if (digits !== input.value) input.value = digits;
    }
  });
  // "482 913" pasted whole must not be cut to five digits by maxlength.
  document.addEventListener('paste', (e) => {
    const input = e.target;
    if (!input.dataset || !('code' in input.dataset)) return;
    e.preventDefault();
    input.value = (e.clipboardData?.getData('text') ?? '').replace(/\D/g, '').slice(0, 6);
    input.dispatchEvent(new Event('input', { bubbles: true }));
  });

  /** What a page needs once it is in place. Also for one that only waits, or is a picture under a finger (runtime.js). */
  K.dress = (page) => {
    for (const area of page.querySelectorAll('.composer textarea')) if (area.value) grow(area);
    fitRows(page);
  };

  document.addEventListener('painted', (e) => {
    K.closeMenu();
    const root = phone();
    const entry = e.detail;
    if (!['sheet', 'dialog'].includes(S.screens.get(entry?.id)?.kind)) {
      if (snacking && snacking.at !== entry) dropSnack(); // another page
      front = entry;
    }
    const page = root.querySelector(':scope > .page:not(.leaving)');
    page?.classList.toggle('has-tabbar', root.dataset.tabbar === 'on');
    // `kept`: the page in front is the very one that was there. `ready`: it had been waiting, dressed and in its place.
    if (page && !e.kept && !e.ready) {
      K.dress(page);
      const body = page.querySelector(':scope > .body.chat');
      const settle = () => { if (body?.isConnected) body.scrollTop = body.scrollHeight; };
      settle();
      if (document.fonts.status !== 'loaded') document.fonts.ready.then(settle);
    }
    for (const layer of root.querySelectorAll(':scope > .overlay')) K.dress(layer);
    placeSnack();
  });

  /* ---- gestures: a row or a message dragged left ------------------------- */
  const SLOP = 8; // px before a finger counts as dragging
  const REPLY_AT = 48;
  const REPLY_MAX = 80;
  let drag = null;
  let swallow = false; // the click that ends a drag is not a tap
  const handles = (node, act) => { for (let n = node; n; n = n.parentElement) if (bound.get(n)?.has(act)) return true; return false; };
  const later = (fn) => setTimeout(fn, reduced() ? 0 : 200);

  const release = (fire) => {
    const d = drag;
    drag = null;
    if (!d?.live) return;
    swallow = true;
    setTimeout(() => { swallow = false; });
    d.node.classList.add('settling');
    d.node.style.transform = '';
    d.box.classList.remove('open');
    const action = d.row ? d.box.querySelector(':scope > .swipe-action') : d.cue;
    if (fire && d.armed) action.click();
    later(() => {
      if (drag?.node === d.node) return;
      d.node.classList.remove('settling');
      d.box.classList.remove('moving');
      d.cue?.remove();
    });
  };

  document.addEventListener('pointerdown', (e) => {
    swallow = false;
    if (!e.isPrimary || e.button !== 0 || !phone()?.contains(e.target) || e.target.closest('input, textarea')) return;
    const row = e.target.closest('.swipe > .row');
    const node = row ?? e.target.closest('.msg:not([data-still])');
    if (!node || (!row && !handles(node, 'reply'))) return;
    const box = row ? row.parentElement : node;
    const from = row && box.classList.contains('open') ? -box.querySelector(':scope > .swipe-action').offsetWidth : 0;
    drag = { node, box, row: !!row, from, x: e.clientX, y: e.clientY, id: e.pointerId, live: false, armed: false };
  });

  document.addEventListener('pointermove', (e) => {
    const d = drag;
    if (!d || e.pointerId !== d.id) return;
    const dx = e.clientX - d.x;
    const dy = e.clientY - d.y;
    if (!d.live) {
      // Up or down is the page scrolling; right is not ours unless an open row is closing.
      if ((Math.abs(dy) > SLOP && Math.abs(dy) >= Math.abs(dx)) || (dx > SLOP && !d.from) || !e.buttons) { drag = null; return; }
      if (Math.abs(dx) < SLOP || Math.abs(dx) < Math.abs(dy) * 1.5) return;
      d.live = true;
      d.node.setPointerCapture?.(d.id);
      d.node.classList.remove('settling');
      d.box.classList.add('moving');
      if (!d.row) {
        d.node.querySelector(':scope > .reply-cue')?.remove();
        d.cue = el(`<button type="button" class="reply-cue" tabindex="-1" data-act="reply" aria-label="${esc(t('kit.reply'))}">${K.icon('reply', { size: 20 })}</button>`);
        d.cue.dataset.msg = d.node.dataset.msg ?? '';
        d.node.append(d.cue);
      }
    }
    const x = Math.max(d.row ? -d.node.offsetWidth : -REPLY_MAX, Math.min(0, d.from + dx));
    d.node.style.transform = `translateX(${x}px)`;
    const armed = d.row ? -x > d.node.offsetWidth / 3 : -x >= REPLY_AT;
    if (armed && !d.armed && navigator.userActivation?.hasBeenActive) navigator.vibrate?.(10);
    d.armed = armed;
    d.cue?.classList.toggle('armed', armed);
  });

  document.addEventListener('pointerup', (e) => { if (e.pointerId === drag?.id) release(true); });
  document.addEventListener('pointercancel', (e) => { if (e.pointerId === drag?.id) release(false); });
  // A mouse would otherwise pick the link up and carry it off.
  document.addEventListener('dragstart', (e) => { if (leaving || e.target.closest?.('.swipe, .msg')) e.preventDefault(); });
  document.addEventListener('click', (e) => {
    if (!e.isTrusted) return;
    const open = !swallow && e.target.closest?.('.swipe.open > .row');
    if (!swallow && !open) return;
    swallow = false;
    e.preventDefault();
    e.stopPropagation();
    if (open) open.parentElement.classList.remove('open');
  }, true);

  /* ---- gestures: a page dragged right goes back ------------------------- */
  // Here is decided whose drag it is and how far the finger has gone; runtime.js moves the pages (S.drag).
  // Recording, typing, sliders and anything that scrolls sideways keep their own drag,
  // and a drag that starts on an open row closes the row.
  const PAGE_SLOP = 10;
  const PACE = 100; // ms: how fast the finger goes is asked of its last tenth of a second
  let leaving = null; // { x, y, id, own, live, trail }
  document.addEventListener('pointerdown', (e) => {
    if (!e.isPrimary || leaving?.live) return;
    leaving = null;
    const root = phone();
    if (e.button !== 0 || !root?.contains(e.target)) return;
    let { target } = e;
    let node = target.closest('#phone > .page');
    // A page that is still opening takes no taps (the veil has them, runtime.js), but a finger may take it back.
    if (target.matches('.hold') && root.dataset.moving === 'all') {
      target = document.elementsFromPoint(e.clientX, e.clientY).find((n) => n !== e.target) ?? root;
      if (!target.closest('.overlay, .menu-layer, .snack-host')) node = root.querySelector(':scope > .page:not(.leaving)');
    }
    if (!node) return;
    const own = node.dataset.leave === 'cross'; // something of its own to close; runtime.js marks the page
    if (!node.dataset.leave || target.closest('input, textarea, .composer, .swipe.open')) return;
    const wide = target.closest('[data-scroll-x]');
    if (wide && wide.scrollWidth > wide.clientWidth) return; // a zoomed photo is moved, not left
    leaving = { x: e.clientX, y: e.clientY, id: e.pointerId, own, live: false, trail: [[e.clientX, e.timeStamp]] };
  });
  document.addEventListener('pointermove', (e) => {
    const d = leaving;
    if (!d || e.pointerId !== d.id) return;
    const dx = e.clientX - d.x;
    const dy = e.clientY - d.y;
    d.trail.push([e.clientX, e.timeStamp]);
    if (!d.live) {
      if ((Math.abs(dy) > PAGE_SLOP && Math.abs(dy) >= Math.abs(dx)) || dx < -PAGE_SLOP || !e.buttons) { leaving = null; return; }
      if (dx < PAGE_SLOP || dx < Math.abs(dy) * 1.5) return;
      if (String(getSelection()) || !S.drag.start(d.own)) { leaving = null; return; }
      d.live = true;
      d.x += PAGE_SLOP; // it follows from here, so it does not jump
      phone().setPointerCapture?.(d.id); // the page may be drawn again under the finger
    }
    S.drag.move(e.clientX - d.x);
  });
  const lift = (e) => {
    const d = leaving;
    if (!d || e.pointerId !== d.id) return;
    leaving = null;
    if (!d.live) return;
    swallow = true; // the drag was not a tap on whatever it began on
    setTimeout(() => { swallow = false; });
    const [x, since] = d.trail.find(([, at]) => e.timeStamp - at <= PACE) ?? [e.clientX, e.timeStamp];
    const speed = (e.clientX - x) / Math.max(1, e.timeStamp - since);
    if (e.type === 'pointerup') S.drag.end(e.clientX - d.x, speed); else S.drag.end(0, -Infinity); // taken away: it stays
  };
  document.addEventListener('pointerup', lift);
  document.addEventListener('pointercancel', lift);

  /* ---- gestures: a sheet pulled down ------------------------------------ */
  let pull = null;
  document.addEventListener('pointerdown', (e) => {
    pull = null;
    const head = e.isPrimary && e.button === 0 ? e.target.closest?.('#phone > .overlay.kind-sheet .sheet-head') : null;
    if (!head || e.target.closest('button, input, textarea, a')) return;
    const sheet = head.closest('.overlay');
    const dark = phone().querySelector(':scope > .scrim');
    for (const n of [sheet, dark]) { n?.classList.remove('enter'); if (n) n.style.transition = ''; } // it would hold them still
    sheet.setPointerCapture?.(e.pointerId);
    pull = { sheet, dark, high: sheet.offsetHeight, id: e.pointerId, y: e.clientY, from: e.timeStamp, by: 0 };
  });
  /** The sheet that far down, and the dark behind it by as much weaker. */
  const lower = ({ sheet, dark, high }, by) => {
    sheet.style.transform = by ? `translateY(${by}px)` : '';
    if (dark) dark.style.opacity = by ? String(Math.max(0, 1 - by / high)) : '';
  };
  document.addEventListener('pointermove', (e) => {
    const d = pull;
    if (!d || e.pointerId !== d.id) return;
    d.by = Math.max(0, e.clientY - d.y);
    lower(d, d.by);
  });
  const letGo = (e) => {
    const d = pull;
    if (!d || e.pointerId !== d.id) return;
    pull = null;
    const flick = d.by > 24 && d.by / Math.max(1, e.timeStamp - d.from) > 0.4; // px a millisecond
    const shut = e.type === 'pointerup' && (d.by > 80 || flick);
    if (shut && S.dropSheet(d.by)) return; // it goes on down from where the finger left it (runtime.js)
    // Let go early, or a gallery picture, which stays open.
    if (!reduced()) { d.sheet.style.transition = 'transform var(--base) var(--settle)'; if (d.dark) d.dark.style.transition = 'opacity var(--base) var(--settle)'; }
    lower(d, 0);
  };
  document.addEventListener('pointerup', letGo);
  document.addEventListener('pointercancel', letGo);

  // iOS Safari only applies :active when a touch listener exists.
  document.addEventListener('touchstart', () => {}, { passive: true });
})();
