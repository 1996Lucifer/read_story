// Runs the recogniser away from the page's own thread, so the page never stutters.
importScripts('tinyasr_engine.js');

let engine = null;

async function load(url) {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`${url}: ${response.status}`);
  const bytes = new Uint8Array(await response.arrayBuffer());
  if (bytes[0] !== 0x1f || bytes[1] !== 0x8b) return bytes; // the server has unpacked it already
  const unpacked = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
  return new Uint8Array(await new Response(unpacked).arrayBuffer());
}

// Waiting audio. It is worked off piece by piece, so a reset gets through at once and drops what is outdated;
// when the device falls behind, everything that waits is recognised in one go.
let queue = [];
let busy = false;

function fail(e) {
  self.postMessage({ type: 'error', message: String((e && e.message) || e) });
}

function next() {
  if (!queue.length) {
    busy = false;
    return;
  }
  const first = queue.shift();
  try {
    let changed;
    if (first.type === 'finish') {
      changed = engine.finish();
    } else {
      const parts = [first.pcm];
      while (queue.length && queue[0].type === 'audio' && queue[0].language === first.language) {
        parts.push(queue.shift().pcm);
      }
      const pcm = new Float32Array(parts.reduce((n, p) => n + p.length, 0));
      let at = 0;
      for (const p of parts) {
        pcm.set(p, at);
        at += p.length;
      }
      changed = engine.push(pcm, first.language);
    }
    if (changed) self.postMessage({ type: 'text', text: engine.text, reset: first.reset });
  } catch (e) {
    fail(e);
  }
  setTimeout(next); // lets waiting messages in first
}

self.onmessage = async ({ data }) => {
  try {
    if (data.type === 'init') {
      engine = await TinyAsrEngine.create(...await Promise.all(
        ['tinyasr.wasm', 'models/sanskrit.tzfz', 'models/silero_vad.onnxz'].map(load)));
      self.postMessage({ type: 'ready' });
    } else if (data.type === 'reset') {
      queue = [];
      engine.reset();
    } else {
      queue.push(data);
      if (!busy) {
        busy = true;
        setTimeout(next);
      }
    }
  } catch (e) {
    fail(e);
  }
};
