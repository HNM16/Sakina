// A real QR code, drawn as SVG. ISO/IEC 18004: byte mode, versions 1 to 10,
// all four correction levels, all eight masks scored. No library, no network.
//
//   Sakina.kit.qr('https://sakina.tj/nekruz_r', { size: 240, label: '…' })
//     size   outer edge in px, white plate included (it needs the plate to scan)
//     level  'L' | 'M' | 'Q' | 'H', default 'M'
//     label  what a screen reader says; required in practice
//   Sakina.kit.qrModules(text, { level }) -> array of rows of booleans, for tests
//
// The plate is white and the code near-black in both themes on purpose: many
// cheap cameras do not read a light code on a dark ground. Nothing is laid over
// it: no logo, no rounded dots, no colour.
// Checked with OpenCV: see the end of docs/design/reports/people-brief.md.
// Owned by the People manager.
(() => {
  const S = window.Sakina;

  // Codewords per version 1..10, and the blocks for each level:
  // [correction codewords per block, blocks, data codewords, blocks, data codewords]
  const TOTAL = [0, 26, 44, 70, 100, 134, 172, 196, 242, 292, 346];
  const BLOCKS = {
    L: [0, [7, 1, 19], [10, 1, 34], [15, 1, 55], [20, 1, 80], [26, 1, 108], [18, 2, 68], [20, 2, 78], [24, 2, 97], [30, 2, 116], [18, 2, 68, 2, 69]],
    M: [0, [10, 1, 16], [16, 1, 28], [26, 1, 44], [18, 2, 32], [24, 2, 43], [16, 4, 27], [18, 4, 31], [22, 2, 38, 2, 39], [22, 3, 36, 2, 37], [26, 4, 43, 1, 44]],
    Q: [0, [13, 1, 13], [22, 1, 22], [18, 2, 17], [26, 2, 24], [18, 2, 15, 2, 16], [24, 4, 19], [18, 2, 14, 4, 15], [22, 4, 18, 2, 19], [20, 4, 16, 4, 17], [24, 6, 19, 2, 20]],
    H: [0, [17, 1, 9], [28, 1, 16], [22, 2, 13], [16, 4, 9], [22, 2, 11, 2, 12], [28, 4, 15], [26, 4, 13, 1, 14], [26, 4, 14, 2, 15], [24, 4, 12, 4, 13], [28, 6, 15, 2, 16]],
  };
  const LEVEL_BITS = { L: 1, M: 0, Q: 3, H: 2 };
  const ALIGN = [[], [], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34], [6, 22, 38], [6, 24, 42], [6, 26, 46], [6, 28, 50]];

  // GF(256) with the QR polynomial 0x11D.
  const EXP = new Uint8Array(512), LOG = new Uint8Array(256);
  for (let i = 0, x = 1; i < 255; i++) { EXP[i] = x; LOG[x] = i; x <<= 1; if (x & 256) x ^= 0x11d; }
  for (let i = 255; i < 512; i++) EXP[i] = EXP[i - 255];
  const mul = (a, b) => (a && b ? EXP[LOG[a] + LOG[b]] : 0);

  const generator = (n) => {
    let g = [1];
    for (let i = 0; i < n; i++) {
      const next = new Array(g.length + 1).fill(0);
      g.forEach((c, j) => { next[j] ^= c; next[j + 1] ^= mul(c, EXP[i]); });
      g = next;
    }
    return g;
  };
  const correction = (data, n) => {
    const g = generator(n), rest = [...data, ...new Array(n).fill(0)];
    for (let i = 0; i < data.length; i++) {
      const lead = rest[i];
      if (lead) for (let j = 1; j < g.length; j++) rest[i + j] ^= mul(g[j], lead);
    }
    return rest.slice(data.length);
  };

  const codewords = (bytes, version, level) => {
    const [ec, n1, k1, n2 = 0, k2 = 0] = BLOCKS[level][version];
    const room = n1 * k1 + n2 * k2;
    const bits = [];
    const put = (v, n) => { for (let i = n - 1; i >= 0; i--) bits.push((v >> i) & 1); };
    put(4, 4);
    put(bytes.length, version < 10 ? 8 : 16);
    for (const b of bytes) put(b, 8);
    put(0, Math.min(4, room * 8 - bits.length));
    while (bits.length % 8) bits.push(0);
    const data = [];
    for (let i = 0; i < bits.length; i += 8) data.push(bits.slice(i, i + 8).reduce((a, b) => (a << 1) | b, 0));
    for (let i = 0; data.length < room; i++) data.push(i % 2 ? 0x11 : 0xec);

    const blocks = [];
    let at = 0;
    for (const [n, k] of [[n1, k1], [n2, k2]]) for (let i = 0; i < n; i++) { blocks.push(data.slice(at, at + k)); at += k; }
    const fixes = blocks.map((b) => correction(b, ec));
    const out = [];
    for (let i = 0; i < Math.max(k1, k2); i++) for (const b of blocks) if (i < b.length) out.push(b[i]);
    for (let i = 0; i < ec; i++) for (const f of fixes) out.push(f[i]);
    return out;
  };

  // BCH remainder, for the format and version strips.
  const bch = (value, poly, width) => {
    let r = value << width;
    const top = (n) => 31 - Math.clz32(n);
    while (r && top(r) >= width) r ^= poly << (top(r) - width);
    return (value << width) | r;
  };

  const MASKS = [
    (r, c) => (r + c) % 2 === 0, (r) => r % 2 === 0, (r, c) => c % 3 === 0, (r, c) => (r + c) % 3 === 0,
    (r, c) => (Math.floor(r / 2) + Math.floor(c / 3)) % 2 === 0, (r, c) => ((r * c) % 2) + ((r * c) % 3) === 0,
    (r, c) => (((r * c) % 2) + ((r * c) % 3)) % 2 === 0, (r, c) => (((r + c) % 2) + ((r * c) % 3)) % 2 === 0,
  ];

  const skeleton = (version) => {
    const n = 17 + 4 * version;
    const m = Array.from({ length: n }, () => new Array(n).fill(null)); // null = free for data
    const finder = (r, c) => {
      for (let i = -1; i <= 7; i++) for (let j = -1; j <= 7; j++) {
        if (r + i < 0 || c + j < 0 || r + i >= n || c + j >= n) continue;
        const ring = Math.max(Math.abs(i - 3), Math.abs(j - 3));
        m[r + i][c + j] = ring !== 2 && ring < 4;
      }
    };
    finder(0, 0); finder(0, n - 7); finder(n - 7, 0);
    for (const r of ALIGN[version]) for (const c of ALIGN[version]) {
      if (m[r][c] !== null) continue; // the three that would land on a finder
      for (let i = -2; i <= 2; i++) for (let j = -2; j <= 2; j++) m[r + i][c + j] = Math.max(Math.abs(i), Math.abs(j)) !== 1;
    }
    for (let i = 8; i < n - 8; i++) { m[6][i] = i % 2 === 0; m[i][6] = i % 2 === 0; }
    for (let i = 0; i < 9; i++) { m[8][i] ??= false; m[i][8] ??= false; }
    for (let i = 0; i < 8; i++) { m[8][n - 1 - i] ??= false; m[n - 1 - i][8] ??= false; }
    m[n - 8][8] = true;
    if (version >= 7) {
      const v = bch(version, 0x1f25, 12);
      for (let i = 0; i < 18; i++) { const on = ((v >> i) & 1) === 1, a = Math.floor(i / 3), b = n - 11 + (i % 3); m[a][b] = on; m[b][a] = on; }
    }
    return m;
  };

  const stampFormat = (m, level, mask) => {
    const n = m.length, f = bch((LEVEL_BITS[level] << 3) | mask, 0x537, 10) ^ 0x5412;
    const bit = (i) => ((f >> i) & 1) === 1;
    for (let i = 0; i < 15; i++) {
      // around the top left finder, then split between the other two
      if (i < 6) m[i][8] = bit(i); else if (i < 8) m[i + 1][8] = bit(i); else if (i === 8) m[8][7] = bit(i); else m[8][14 - i] = bit(i);
      if (i < 8) m[8][n - 1 - i] = bit(i); else m[n - 15 + i][8] = bit(i);
    }
  };

  const penalty = (m) => {
    const n = m.length;
    let p = 0, dark = 0;
    const lines = [...m, ...m.map((_, c) => m.map((row) => row[c]))];
    for (const line of lines) {
      let run = 1;
      for (let i = 1; i <= n; i++) {
        if (i < n && line[i] === line[i - 1]) run++;
        else { if (run >= 5) p += run - 2; run = 1; }
      }
      const s = line.map((x) => (x ? '1' : '0')).join('');
      for (const bad of ['10111010000', '00001011101']) for (let i = s.indexOf(bad); i >= 0; i = s.indexOf(bad, i + 1)) p += 40;
    }
    for (let r = 0; r < n; r++) for (let c = 0; c < n; c++) {
      if (m[r][c]) dark++;
      if (r && c && m[r][c] === m[r - 1][c] && m[r][c] === m[r][c - 1] && m[r][c] === m[r - 1][c - 1]) p += 3;
    }
    return p + Math.floor(Math.abs((dark * 20) / (n * n) - 10)) * 10;
  };

  const encode = (text, level = 'M') => {
    const bytes = [...new TextEncoder().encode(String(text ?? ''))];
    const lv = BLOCKS[level] ? level : 'M';
    let version = 1;
    for (; version <= 10; version++) {
      const [, n1, k1, n2 = 0, k2 = 0] = BLOCKS[lv][version];
      if (12 + (version < 10 ? 0 : 8) + bytes.length * 8 <= (n1 * k1 + n2 * k2) * 8) break;
    }
    if (version > 10) throw new Error(`qr: ${bytes.length} bytes is too long for level ${lv}`);

    const words = codewords(bytes, version, lv);
    if (words.length !== TOTAL[version]) throw new Error('qr: block table is wrong');
    const base = skeleton(version), n = base.length;
    const free = base.map((row) => row.map((x) => x === null));
    let k = 0;
    for (let right = n - 1; right > 0; right -= 2) {
      if (right === 6) right = 5; // the vertical timing line
      const up = ((n - 1 - right) >> 1) % 2 === 0;
      for (let i = 0; i < n; i++) for (const c of [right, right - 1]) {
        const r = up ? n - 1 - i : i;
        if (!free[r][c]) continue;
        base[r][c] = k < words.length * 8 && ((words[k >> 3] >> (7 - (k & 7))) & 1) === 1;
        k++;
      }
    }
    let best = null, least = Infinity;
    MASKS.forEach((mask, i) => {
      const m = base.map((row, r) => row.map((x, c) => (free[r][c] ? x !== mask(r, c) : x)));
      stampFormat(m, lv, i);
      const p = penalty(m);
      if (p < least) { least = p; best = m; }
    });
    return best;
  };

  S.kit.qrModules = (text, { level } = {}) => encode(text, level);

  S.kit.qr = (text, { size = 240, level = 'M', label = '' } = {}) => {
    const m = encode(text, level), edge = m.length + 8; // four quiet modules each side
    let d = '';
    m.forEach((row, r) => {
      for (let c = 0; c < row.length; c++) {
        if (!row[c]) continue;
        let w = 1;
        while (row[c + w]) w++;
        d += `M${c + 4} ${r + 4}h${w}v1h-${w}z`;
        c += w;
      }
    });
    return `<svg class="people-qr" width="${size}" height="${size}" viewBox="0 0 ${edge} ${edge}" shape-rendering="crispEdges" role="img" aria-label="${S.esc(label)}"><path d="${d}"/></svg>`;
  };
})();
