// TinyASR in the browser (WebAssembly). Used by tinyasr_worker.js; runs in Node too, for tests.
class TinyAsrEngine {
  // wasm, model, vad: Uint8Array
  static async create(wasm, model, vad) {
    const engine = new TinyAsrEngine();
    const now = () => performance.now() / 1000;
    const { instance } = await WebAssembly.instantiate(wasm, { env: { now } });
    engine.x = instance.exports;
    engine.session = 0;
    engine.clear();
    const m = engine.put(model), v = engine.put(vad), err = engine.x.asr_alloc(512);
    engine.models = engine.x.tinyasr_load(m, model.length, v, vad.length, err, 512);
    const reason = engine.models ? '' : engine.string(err);
    engine.x.asr_free(m, model.length);
    engine.x.asr_free(v, vad.length);
    engine.x.asr_free(err, 512);
    if (!engine.models) throw new Error(reason);
    return engine;
  }

  put(bytes) {
    const p = this.x.asr_alloc(bytes.length);
    new Uint8Array(this.x.memory.buffer).set(bytes, p);
    return p;
  }

  string(p) {
    const memory = new Uint8Array(this.x.memory.buffer);
    return new TextDecoder().decode(memory.subarray(p, memory.indexOf(0, p)));
  }

  clear() {
    this.done = '';
    this.open = '';
  }

  get text() {
    return (this.done + this.open).trim();
  }

  // pcm: Float32Array, 16 kHz mono. Returns true if the text may have changed.
  push(pcm, language) {
    if (!this.session) {
      const lang = new TextEncoder().encode(language + '\0'), l = this.put(lang), err = this.x.asr_alloc(512);
      this.session = this.x.tinyasr_session_new(this.models, l, this.x.asr_clock(), 0, 1, err, 512);
      const reason = this.session ? '' : this.string(err);
      this.x.asr_free(l, lang.length);
      this.x.asr_free(err, 512);
      if (!this.session) throw new Error(reason);
    }
    const p = this.put(new Uint8Array(pcm.buffer, pcm.byteOffset, pcm.byteLength));
    const json = this.string(this.x.tinyasr_session_push(this.session, p, pcm.length));
    this.x.asr_free(p, pcm.byteLength);
    return this.apply(json);
  }

  // The reader stopped: settles the last words, the text stays.
  finish() {
    if (!this.session) return false;
    const changed = this.apply(this.string(this.x.tinyasr_session_finish(this.session)));
    this.x.tinyasr_session_free(this.session);
    this.session = 0;
    return changed;
  }

  // Forgets what was heard.
  reset() {
    if (this.session) this.x.tinyasr_session_free(this.session);
    this.session = 0;
    this.clear();
  }

  apply(json) {
    const join = (words) => (words || []).map((w) => (w.join ? '' : ' ') + w.text).join('');
    let changed = false;
    for (const e of JSON.parse(json)) {
      if (e.type === 'commit') {
        this.done = (this.done + join(e.words)).slice(-800); // scoring looks at the newest words only
        this.open = '';
        changed = true;
      } else if (e.type === 'partial') {
        this.open = join(e.open) + join(e.tail);
        changed = true;
      }
    }
    return changed;
  }
}

if (typeof module !== 'undefined') module.exports = { TinyAsrEngine };
