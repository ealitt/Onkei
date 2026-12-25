// How the mix reaches the speaker. iOS suspends plain Web Audio when the
// screen locks unless the page has a "playback" audio session, and it only
// shows lock screen controls for a media element. So every mode pairs the
// AudioContext with an <audio> element:
//
//   direct  the context plays; the element loops silence beside it
//   stream  the context feeds the element, and the element plays

export type OutputMode = 'direct' | 'stream';

export function claimPlaybackSession(): void {
  const session = (navigator as Navigator & { audioSession?: { type: string } }).audioSession;
  if (session) session.type = 'playback';
}

/** Mono 16-bit WAV with nothing in it. */
export function silentWav(seconds: number, rate = 8000): Blob {
  const size = seconds * rate * 2;
  const view = new DataView(new ArrayBuffer(44 + size));
  const text = (at: number, value: string) => [...value].forEach((c, i) => view.setUint8(at + i, c.charCodeAt(0)));
  text(0, 'RIFF'); view.setUint32(4, 36 + size, true); text(8, 'WAVEfmt ');
  view.setUint32(16, 16, true); view.setUint16(20, 1, true); view.setUint16(22, 1, true);
  view.setUint32(24, rate, true); view.setUint32(28, rate * 2, true);
  view.setUint16(32, 2, true); view.setUint16(34, 16, true);
  text(36, 'data'); view.setUint32(40, size, true);
  return new Blob([view], { type: 'audio/wav' });
}

export class Output {
  readonly element: HTMLAudioElement;
  private silence: string | null = null;

  constructor() {
    this.element = document.createElement('audio');
    this.element.setAttribute('playsinline', '');
    this.element.loop = true;
    document.body.append(this.element);
  }

  connect(node: AudioNode, mode: OutputMode): void {
    const context = node.context as AudioContext;
    this.element.pause();
    if (mode === 'stream') {
      const target = context.createMediaStreamDestination();
      node.connect(target);
      this.element.removeAttribute('src');
      this.element.srcObject = target.stream;
    } else {
      node.connect(context.destination);
      this.silence ??= URL.createObjectURL(silentWav(10));
      this.element.srcObject = null;
      this.element.src = this.silence;
    }
  }
}
