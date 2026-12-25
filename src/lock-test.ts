// A page that settles, on a real iPhone, which way of playing keeps going
// behind a locked screen. Results go to the local server when there is one.
import { claimPlaybackSession, Output, type OutputMode } from './audio/output.ts';
import { RECORDED, soundUrl } from './shared/catalog.ts';

type Method = 'context' | OutputMode | 'file';
const METHODS: Record<Method, string> = {
  direct: 'Standard: Web Audio beside a silent media element',
  stream: 'Media stream: Web Audio through a media element',
  context: 'Web Audio on its own',
  file: 'A plain audio file, with no mixing',
};

interface Running {
  /** Seconds of audio played so far. */
  position(): number;
  stop(): void;
}

const rain = RECORDED.find((sound) => sound.id === 'rain')!;
const standalone = matchMedia('(display-mode: standalone)').matches;
document.querySelector('#context')!.textContent = standalone
  ? 'Running from the Home Screen.'
  : 'Running in the browser. Add Onkei to the Home Screen and open the test from there, because that is where it counts.';

async function start(method: Method): Promise<Running> {
  claimPlaybackSession();
  if (method === 'file') {
    const audio = new Audio(soundUrl(rain));
    audio.loop = true;
    const from = audio.currentTime;
    await audio.play();
    return { position: () => audio.currentTime - from, stop: () => audio.pause() };
  }
  const context = new AudioContext({ latencyHint: 'playback' });
  const resumed = context.resume();
  const gain = new GainNode(context);
  const output = method === 'context' ? null : new Output();
  if (output) output.connect(gain, method as OutputMode);
  else gain.connect(context.destination);
  await Promise.all([resumed, output?.element.play()]);
  const buffer = await context.decodeAudioData(await (await fetch(soundUrl(rain))).arrayBuffer());
  const source = new AudioBufferSourceNode(context, { buffer, loop: true, loopStart: rain.loopStart, loopEnd: rain.loopEnd });
  source.connect(gain);
  source.start(0, rain.loopStart);
  return {
    position: () => context.currentTime,
    stop: () => {
      output?.element.pause();
      output?.element.remove();
      void context.close();
    },
  };
}

let current: { stop(): void } | null = null;

function addTest(method: Method): void {
  const item = document.createElement('li');
  item.innerHTML = '<strong></strong><br><button type="button">Start</button><output></output>'
    + '<div class="answers" hidden><button type="button">It kept playing</button><button type="button">It stopped</button></div>';
  item.querySelector('strong')!.textContent = METHODS[method];
  const [startButton, kept, stopped] = item.querySelectorAll('button') as unknown as [HTMLButtonElement, HTMLButtonElement, HTMLButtonElement];
  const status = item.querySelector('output')!;
  const answers = item.querySelector<HTMLElement>('.answers')!;
  let measured: { hiddenSeconds: number; audioSeconds: number | null } | null = null;

  startButton.onclick = async () => {
    current?.stop();
    answers.hidden = true;
    status.textContent = 'Starting…';
    try {
      const running = await start(method);
      let hidden: { at: number; position: number } | null = null;
      const onVisibility = () => {
        if (document.hidden) hidden = { at: Date.now(), position: running.position() };
        else if (hidden) {
          const hiddenSeconds = Math.round((Date.now() - hidden.at) / 1000);
          // A looping file starts over, so its position says nothing after a loop.
          const audioSeconds = method === 'file' ? null : Math.round(running.position() - hidden.position);
          measured = { hiddenSeconds, audioSeconds };
          status.textContent = `Locked for ${hiddenSeconds} s${audioSeconds === null ? '' : `, audio ran for ${audioSeconds} s`}. What did you hear?`;
          answers.hidden = false;
        }
      };
      document.addEventListener('visibilitychange', onVisibility);
      current = {
        stop() {
          document.removeEventListener('visibilitychange', onVisibility);
          running.stop();
        },
      };
      status.textContent = 'Playing. Lock the phone now.';
    } catch (error) {
      status.textContent = `Could not start: ${(error as Error).message}`;
    }
  };

  const answer = async (heard: boolean) => {
    current?.stop();
    current = null;
    answers.hidden = true;
    const result = { method, heard, ...measured, standalone, userAgent: navigator.userAgent, at: new Date().toISOString() };
    const sent = await fetch('/api/lock-test', {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(result),
    }).then((response) => response.ok, () => false);
    status.textContent = `${heard ? 'Kept playing' : 'Stopped'} (locked ${measured?.hiddenSeconds} s, audio ${measured?.audioSeconds ?? '?'} s). ${sent ? 'Saved on your Mac.' : 'Note this down.'}`;
  };
  kept.onclick = () => void answer(true);
  stopped.onclick = () => void answer(false);
  document.querySelector('#tests')!.append(item);
}

for (const method of Object.keys(METHODS) as Method[]) addTest(method);
