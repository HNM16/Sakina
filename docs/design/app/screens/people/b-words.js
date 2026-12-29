// Words added in the repairs after the review board: the call that goes on while you
// are elsewhere, and reporting. Employee B; the rest of the People words are in 0-words.js.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  window.Sakina.strings({
    /* the bar over a call that is still going */
    'people.call.bar': w('Звонок: {name}, {time}', 'Занг: {name}, {time}', 'Call: {name}, {time}'),
    'people.call.bar_calling': w('Звоним: {name}', 'Занг мезанем: {name}', 'Calling {name}'),
    'people.call.bar_incoming': w('{name} звонит', '{name} занг мезанад', '{name} is calling'),
    'people.call.bar_lost': w('Соединяем снова: {name}', 'Аз нав пайваст мекунем: {name}', 'Reconnecting: {name}'),
    'people.call.return': w('Вернуться к звонку', 'Ба занг баргаштан', 'Return to the call'),
    'people.call.busy': w('Сначала завершите этот звонок', 'Аввал ин зангро тамом кунед', 'End this call first'),

    /* report: one sheet for a stranger, a channel and a message */
    'people.report.do': w('Пожаловаться', 'Шикоят кардан', 'Report'),
    'people.report.spam': w('Спам или реклама', 'Спам ё реклама', 'Spam or advertising'),
    'people.report.fraud': w('Обманывают или просят деньги', 'Фиреб медиҳанд ё пул мепурсанд', 'A scam, or asking for money'),
    'people.report.abuse': w('Оскорбления или угрозы', 'Таҳқир ё таҳдид', 'Insults or threats'),
    'people.report.sexual': w('Сексуальные материалы', 'Маводи шаҳвонӣ', 'Sexual content'),
    'people.report.child': w('Вред ребёнку', 'Зарар ба кӯдак', 'Harm to a child'),
    'people.report.other': w('Другое', 'Чизи дигар', 'Something else'),
    'people.report.sent': w('Жалоба отправлена', 'Шикоят фиристода шуд', 'Report sent'),
    'people.report.offline': w('Нет связи. Отправить можно, когда она появится.', 'Алоқа нест. Вақте пайдо шавад, фиристодан мумкин мешавад.', 'No connection. You can send it when you are back online.'),
  });
})();
