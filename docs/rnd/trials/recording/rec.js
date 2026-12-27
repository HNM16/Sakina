// The sound behind both trial pages. Nothing is sent anywhere: a recording lives in this tab's memory.
(() => {
  const R = (window.Rec = {});
  const DB_FLOOR = -50; // quieter than this is drawn as nothing
  const DB_FULL = -12; // this loud or louder is a full bar

  // Speech-like loudness for a browser that gives no microphone: words, short gaps, a breath.
  const PHRASE = [0, 8, 19, 26, 21, 9, 4, 14, 27, 30, 22, 17, 6, 0, 0, 11, 23, 28, 18, 24, 15, 7, 3, 12, 25, 20, 10, 2, 0, 0, 0, 5, 16, 22, 29, 24, 13, 19, 8, 0];
  R.made = (ms) => PHRASE[Math.floor(ms / 100) % PHRASE.length];

  R.opts = { noiseSuppression: true, echoCancellation: true, autoGainControl: false, channelCount: 1 };
  R.canRecord = () => !!(navigator.mediaDevices?.getUserMedia && window.MediaRecorder && (window.AudioContext || window.webkitAudioContext));
  R.type = (list) => list.find((t) => window.MediaRecorder?.isTypeSupported?.(t));
  R.stream = () => navigator.mediaDevices.getUserMedia({ audio: R.opts });

  // One AudioContext, woken by the first touch.
  let ac;
  R.wake = () => {
    const C = window.AudioContext || window.webkitAudioContext;
    if (!C) return;
    ac ??= new C();
    if (ac.state === 'suspended') ac.resume();
  };

  /* A recording. It exists at once; `ready` resolves when sound is really being taken.
     want(): 'mic' | 'made'. refused(): the browser said no. silent(): the made level is switched to silence. */
  R.start = ({ want, refused, silent }) => {
    const s = { values: [], level: 0, t0: 0, real: false, stopped: null };
    let timer, recorder, source, analyser, stream;
    const chunks = [];
    s.elapsed = () => (s.t0 ? (s.t1 ?? performance.now()) - s.t0 : 0);
    const read = () => {
      if (!s.real) return silent() ? 0 : R.made(s.elapsed());
      const data = new Float32Array(analyser.fftSize);
      analyser.getFloatTimeDomainData(data);
      let sum = 0;
      for (const v of data) sum += v * v;
      const db = 10 * Math.log10(sum / data.length || 1e-12);
      return db <= DB_FLOOR ? 0 : Math.min(31, Math.round(((db - DB_FLOOR) / (DB_FULL - DB_FLOOR)) * 31));
    };
    const tick = () => {
      const due = Math.floor(s.elapsed() / 100);
      if (s.values.length >= due) return;
      s.level = read();
      while (s.values.length < due) s.values.push(s.level);
      s.onvalue?.();
    };
    s.ready = (async () => {
      if (want() === 'mic') {
        try {
          if (!R.canRecord()) throw new Error('no-api');
          R.wake();
          stream = await R.stream();
          source = ac.createMediaStreamSource(stream);
          analyser = ac.createAnalyser();
          analyser.fftSize = 4096;
          source.connect(analyser);
          const mimeType = R.type(['audio/webm;codecs=opus', 'audio/ogg;codecs=opus', 'audio/mp4']);
          recorder = new MediaRecorder(stream, { ...(mimeType ? { mimeType } : {}), audioBitsPerSecond: 16000 });
          recorder.ondataavailable = (e) => { if (e.data.size) chunks.push(e.data); };
          recorder.start();
          s.real = true;
        } catch (e) {
          stream?.getTracks().forEach((t) => t.stop());
          refused(e);
        }
      }
      s.t0 = performance.now();
      timer = setInterval(tick, 25);
    })();
    // Stops once; asking again gives the same answer.
    s.stop = () => (s.stopped ??= (async () => {
      await s.ready;
      tick();
      s.t1 = performance.now();
      clearInterval(timer);
      let url, bytes = 0, type = '';
      if (recorder) {
        await new Promise((done) => { recorder.onstop = done; recorder.stop(); });
        const blob = new Blob(chunks, { type: recorder.mimeType });
        bytes = blob.size;
        type = blob.type;
        url = URL.createObjectURL(blob);
        source.disconnect();
        stream.getTracks().forEach((t) => t.stop());
      }
      const ms = s.t1 - s.t0;
      // the message's wave: at most 128 values from 0 to 31, the loudest of each slice
      const n = Math.min(128, s.values.length);
      const wave = Array.from({ length: n }, (_, i) => Math.max(...s.values.slice(Math.floor((i * s.values.length) / n), Math.floor(((i + 1) * s.values.length) / n))));
      return { seconds: Math.max(1, Math.floor(ms / 1000)), ms, wave, url, bytes, type, real: s.real };
    })());
    return s;
  };
})();
