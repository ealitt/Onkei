// Turns the free source recordings in sounds/sources.json into seamless loops.
//
//   npm run sounds -- [folder of already downloaded <id>.src files]
//
// Needs ffmpeg. Writes public/sounds/<id>.m4a and src/shared/recorded.json.
//
// Each file holds PAD + LOOP + PAD seconds. The pads repeat the audio on the
// other side of the loop point, so the player can loop [PAD, PAD + LOOP]
// without hearing the silence that AAC encoders add at the ends of a file.
import { execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import { access, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { promisify } from 'node:util';

const run = promisify(execFile);
const RATE = 44100;
const LOOP = 80;
const FADE = 4;
const PAD = 0.25;
const TARGET_LUFS = -23;
const root = new URL('..', import.meta.url).pathname;
const outDir = join(root, 'public/sounds');
const cacheDir = process.argv[2] ?? join(tmpdir(), 'onkei-sources');

async function source(sound) {
  const file = join(cacheDir, `${sound.id}.src`);
  try {
    await access(file);
  } catch {
    const res = await fetch(sound.download);
    if (!res.ok) throw new Error(`${sound.id}: download failed with ${res.status}`);
    await writeFile(file, Buffer.from(await res.arrayBuffer()));
  }
  return file;
}

/** Start (seconds) of the steadiest stretch. */
async function pickStart(file, need) {
  const { stdout } = await run('ffmpeg', ['-v', 'error', '-i', file, '-ac', '1', '-ar', '4000', '-f', 's16le', '-'],
    { encoding: 'buffer', maxBuffer: 1 << 30 });
  const pcm = new Int16Array(stdout.buffer, stdout.byteOffset, stdout.length >> 1);
  const level = [];
  for (let s = 0; (s + 1) * 4000 <= pcm.length; s++) {
    let sum = 1;
    for (let i = s * 4000; i < (s + 1) * 4000; i++) sum += pcm[i] * pcm[i];
    level.push(10 * Math.log10(sum / 4000));
  }
  const edge = level.length > need + 10 ? 4 : 0; // skip handling noise at the ends
  let best = { start: 0, score: Infinity };
  for (let s = edge; s + need <= level.length - edge; s++) {
    const part = level.slice(s, s + need);
    const mean = part.reduce((a, b) => a + b, 0) / need;
    const spread = Math.sqrt(part.reduce((a, b) => a + (b - mean) ** 2, 0) / need);
    const score = spread + (Math.max(...part) - mean) / 4;
    if (score < best.score) best = { start: s, score };
  }
  return best.start;
}

/** Filters for one sound, with the gain that brings it to TARGET_LUFS. */
async function levelledFilters(sound, file, start, seconds) {
  const shape = ['highpass=f=25', ...(sound.filter ? [sound.filter] : [])];
  let gain = 0;
  const chain = () => [...shape, `volume=${gain.toFixed(2)}dB`, 'alimiter=limit=0.7:level=false'].join(',');
  // The limiter takes some level back on peaky sounds, so measure twice.
  for (let pass = 0; pass < 2; pass++) {
    const { stderr } = await run('ffmpeg', ['-hide_banner', '-ss', `${start}`, '-t', `${seconds}`, '-i', file,
      '-af', `${chain()},ebur128`, '-f', 'null', '-'], { maxBuffer: 1 << 28 });
    const summary = stderr.slice(stderr.lastIndexOf('Integrated loudness'));
    gain = Math.min(36, gain + TARGET_LUFS - Number(summary.match(/I:\s+(-?[\d.]+) LUFS/)[1]));
  }
  return { filters: chain(), gain };
}

/** Crossfades the tail into the head, then repeats a pad at both ends. */
export function makeLoop(pcm, rate, loopSeconds, fadeSeconds, padSeconds) {
  const loop = loopSeconds * rate;
  const fade = fadeSeconds * rate;
  const pad = Math.round(padSeconds * rate);
  const body = pcm.slice(0, loop * 2);
  for (let i = 0; i < fade; i++) {
    const inGain = Math.sin((i / fade) * (Math.PI / 2));
    const outGain = Math.cos((i / fade) * (Math.PI / 2));
    for (let c = 0; c < 2; c++) {
      body[i * 2 + c] = pcm[i * 2 + c] * inGain + pcm[(loop + i) * 2 + c] * outGain;
    }
  }
  const out = new Float32Array((loop + pad * 2) * 2);
  out.set(body.subarray((loop - pad) * 2), 0);
  out.set(body, pad * 2);
  out.set(body.subarray(0, pad * 2), (pad + loop) * 2);
  return out;
}

async function build(sound) {
  const file = await source(sound);
  const need = LOOP + FADE;
  const start = sound.start ?? (await pickStart(file, need + 1));
  const { filters, gain } = await levelledFilters(sound, file, start, need);
  const { stdout } = await run('ffmpeg', ['-v', 'error', '-ss', `${start}`, '-t', `${need + 0.5}`, '-i', file,
    '-af', filters, '-ac', '2', '-ar', `${RATE}`, '-f', 'f32le', '-'],
    { encoding: 'buffer', maxBuffer: 1 << 28 });
  const pcm = new Float32Array(stdout.buffer.slice(stdout.byteOffset, stdout.byteOffset + stdout.length));
  if (pcm.length < need * RATE * 2) throw new Error(`${sound.id}: recording is shorter than ${need} s`);
  const looped = makeLoop(pcm, RATE, LOOP, FADE, PAD);
  const raw = join(cacheDir, `${sound.id}.f32`);
  const out = join(outDir, `${sound.id}.m4a`);
  await writeFile(raw, Buffer.from(looped.buffer));
  await run('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', `${RATE}`, '-ac', '2', '-i', raw,
    '-c:a', 'aac', '-b:a', '128k', '-map_metadata', '-1', '-fflags', '+bitexact', '-movflags', '+faststart', out]);
  await rm(raw);
  const bytes = await readFile(out);
  console.log(`${sound.id}: from ${start}s, gain ${gain.toFixed(1)} dB, ${(bytes.length / 1024).toFixed(0)} KB`);
  const { download, start: _start, filter: _filter, ...meta } = sound;
  return { ...meta, bytes: bytes.length, rev: createHash('sha256').update(bytes).digest('hex').slice(0, 10), loopStart: PAD, loopEnd: PAD + LOOP };
}

if (process.argv[1] === new URL(import.meta.url).pathname) {
  await mkdir(outDir, { recursive: true });
  await mkdir(cacheDir, { recursive: true });
  const sounds = JSON.parse(await readFile(join(root, 'sounds/sources.json'), 'utf8'));
  const built = await Promise.all(sounds.map(build));
  await mkdir(join(root, 'src/shared'), { recursive: true });
  await writeFile(join(root, 'src/shared/recorded.json'), `${JSON.stringify(built, null, 2)}\n`);
}
