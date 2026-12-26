// you/delete-account: what goes, what stays, and then the code. Employee A.
(() => {
  const S = window.Sakina;
  const CODE = { wrong: '000000' };

  /** Rooms this person owns, by name. */
  const owned = (world, kind) => Object.values(world.rooms).filter((r) => r.kind === kind && r.owner === 'me').map((r) => r.name).join(', ');

  const view = (c) => {
    const { kit: k, t, esc, world } = c;
    const email = S.youA.email();
    const step = ['code', 'wrong'].includes(c.state) ? 'code' : 'tell';
    const cancel = k.button({ label: t('kit.cancel'), close: true });
    const p = (text) => `<p class="dialog-body t-body">${esc(text)}</p>`;
    if (step === 'code') {
      const value = CODE[c.state] ?? '';
      return k.dialog({
        title: t('arrival.code.title'),
        body: t('you.delete.sent', { email }),
        children: [
          `<div class="you-code">${k.field({ kind: 'code', name: 'code', label: t('arrival.code.label'), value, hint: t('arrival.code.hint'), error: c.state === 'wrong' ? t('arrival.code.error.wrong') : undefined })}</div>`,
          p(t('you.delete.never')),
        ],
        actions: [k.button({ label: t('you.delete'), kind: 'danger', act: 'delete', disabled: value.length < 6 }), cancel],
      });
    }
    const channels = owned(world, 'channel');
    const groups = owned(world, 'group');
    const offline = c.state === 'offline';
    return k.dialog({
      title: t('you.delete.title'),
      body: t('you.delete.gone'),
      children: [
        channels ? p(t('you.delete.channels', { names: channels })) : '',
        groups ? p(t('you.delete.groups', { names: groups })) : '',
        p(t('you.delete.stays')),
        p(t('you.delete.never')),
        p(offline ? t('you.delete.offline') : t('you.delete.last', { email })),
      ],
      actions: [k.button({ label: t('you.delete.send'), kind: 'danger', act: 'send', disabled: offline }), cancel],
    });
  };

  S.screen('you/delete-account', {
    dept: 'you',
    title: 'Delete account',
    kind: 'dialog',
    over: 'you/edit',
    states: ['default', 'code', 'wrong', 'offline'],
    why: 'Delete the account, knowing what disappears and what stays',
    needs: 'Deleting an account, confirmed by a code from the email. What happens to the groups and channels this person owns is for the owner to confirm.',
    render: view,
    mount(el, c) {
      let busy = false;
      const input = () => el.querySelector('input[name=code]');
      const button = () => el.querySelector('.dialog-actions > .btn');
      // Only the words inside the dialog change: opening it again would slide it in again.
      const show = (state) => {
        c.params.state = c.state = state;
        el.innerHTML = view(c);
        el.querySelector('h2').id = 'layer-name';
        input().focus({ preventScroll: true });
      };
      el.addEventListener('input', (e) => {
        if (e.target.name !== 'code' || busy) return;
        const digits = e.target.value.replace(/\D/g, '').slice(0, 6);
        e.target.value = digits;
        if (c.state === 'wrong') {
          c.params.state = c.state = 'code';
          S.arrival.note(el, { text: c.t('arrival.code.hint') });
        }
        button().outerHTML = c.kit.button({ label: c.t('you.delete'), kind: 'danger', act: 'delete', disabled: digits.length < 6 });
      });
      const wait = (label, ms, then) => {
        busy = true;
        button().outerHTML = c.kit.button({ label, kind: 'danger', busy: true });
        setTimeout(() => { busy = false; if (el.isConnected) then(); }, ms); // closed meanwhile: nothing happens
      };
      c.kit.on(el, {
        send() {
          if (!busy) wait(c.t('arrival.address.sending'), 700, () => show('code'));
        },
        delete() {
          if (busy) return;
          const code = input().value;
          wait(c.t('you.delete.doing'), 900, () => {
            // the prototype's one wrong code, as on arrival/code
            if (code === CODE.wrong) {
              button().outerHTML = c.kit.button({ label: c.t('you.delete'), kind: 'danger', act: 'delete' });
              c.params.state = c.state = 'wrong';
              S.arrival.note(el, { error: c.t('arrival.code.error.wrong') });
              input().select();
              return;
            }
            S.youA.dropUnsent();
            S.arrival.deleted = S.youA.email().trim().toLowerCase(); // the page has just said it cannot be brought back
            S.arrival.land('arrival', 'arrival/language', 'arrival/address');
            c.kit.snack({ text: c.t('you.delete.done') });
          });
        },
      });
    },
  });
})();
