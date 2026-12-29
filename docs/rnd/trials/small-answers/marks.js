// The five marks. Drawn for this trial on a 24 grid, one line weight, no colour of their own.
// Not copied or traced from any set of emoji or icons. A trial drawing: nobody has judged it yet.
//   line   what stands in the menu, the chip and the naming test
//   full   the same mark filled: what the menu shows when it is already yours
// .e is a small solid part, .d a line that is cut out of a filled mark (see trial.css).
(() => {
  const HEART = 'M12 19.8C7 16.4 3.2 13 3.2 9c0-2.6 2-4.6 4.5-4.6 1.8 0 3.4 1.1 4.3 2.8.9-1.700 2.5-2.8 4.3-2.8 2.500 0 4.500 2 4.500 4.6 0 4-3.8 7.4-8.8 10.800z';
  const THUMB = 'M7.1 11.200l2.9-.8 2.2-5.600c.3-.8 1-1.300 1.8-1.2 1.1.2 1.800 1.200 1.600 2.3l-.6 3.4h4.300c1.300 0 2.200 1.200 1.9 2.400l-1.6 6.600c-.2.9-1 1.600-1.9 1.600H7.1';
  const CUFF = 'M3.5 10.800h3.6V20H3.5z';
  const HANDS = 'M12 15.800V4.3c-.6-1.500-2.7-1.400-2.9.400L8.6 9.500l-2.3 3.300c-.5.800-.5 1.8.2 2.500l2.6 2.7zM12 15.800V4.3c.6-1.500 2.700-1.4 2.900.4l.5 4.8 2.3 3.300c.5.800.5 1.800-.2 2.500l-2.6 2.7z';
  const CUFFS = 'M6.3 15.200l-3 2.6 3.1 3.6 3.100-2.6M17.7 15.200l3 2.6-3.1 3.6-3.100-2.6';
  const face = (inside) => `<circle cx="12" cy="12" r="9.400"/>${inside}`;
  const LAUGH = '<path class="d" d="M7.3 10c.8-1.400 2.400-1.4 3.200 0M13.5 10c.8-1.400 2.400-1.4 3.200 0"/><path class="e" d="M6.8 13h10.400c0 3-2.3 5.3-5.2 5.300S6.8 16 6.8 13z"/>';
  const EYES = '<circle class="e" cx="8.600" cy="9.600" r="1.4"/><circle class="e" cx="15.400" cy="9.600" r="1.4"/><path class="d" d="M8 16.500c1.2-1.6 3.2-2.100 5-1.4"/>';
  const DROP = 'M18.300 13.500c-2 2.900-2.9 4.300-2.9 5.700a2.9 2.9 0 0 0 5.800 0c0-1.400-.9-2.8-2.9-5.700z';

  const MARKS = {
    heart: { line: `<path d="${HEART}"/>`, full: `<path class="f" d="${HEART}"/>` },
    thumb: { line: `<path d="${CUFF}"/><path d="${THUMB}"/>`, full: `<path class="f" d="${CUFF}"/><path class="f" d="${THUMB}z"/><path class="d" d="M7.100 12v8"/>` },
    hands: { line: `<path d="${HANDS}"/><path d="${CUFFS}"/>`, full: `<path class="f" d="${HANDS}"/><path class="f" d="${CUFFS}"/><path class="d" d="M12 5v10.500"/>` },
    laugh: { line: face(LAUGH), full: `<circle class="f" cx="12" cy="12" r="9.400"/>${LAUGH}` },
    // The drop breaks the circle: inside the face it could not be told from an eye at 24 px.
    tear: {
      line: `<path d="M21.400 11a9.400 9.400 0 1 0-9 10.400"/>${EYES}<path d="${DROP}"/>`,
      full: `<circle class="f" cx="12" cy="12" r="9.400"/>${EYES}<path class="d" style="stroke-width:4" d="${DROP}"/><path class="f" d="${DROP}"/>`,
    },
  };
  window.MARKS = MARKS;
  window.MARK_ORDER = ['heart', 'thumb', 'hands', 'laugh', 'tear'];
  window.mark = (name, size, full) => `<svg class="mk" width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true" focusable="false">${MARKS[name][full ? 'full' : 'line']}</svg>`;
})();
