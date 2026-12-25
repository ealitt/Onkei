import type { Layers, SleepTimer } from '../shared/protocol.ts';
import { loadLoop, type LoopBuffer } from './library.ts';
import { claimPlaybackSession, Output, type OutputMode } from './output.ts';
import { planFade } from './sleep.ts';

const RAMP = 0.25;
const RESUME_TIMEOUT = 1500;

interface Layer {
  volume: number;
  loop: LoopBuffer | null;
  gain: GainNode | null;
  source: AudioBufferSourceNode | null;
}

export interface EngineEvents {
  /** Sound could not start without a tap, or has started again. */
  needsTap(needed: boolean): void;
  /** iOS or the lock screen paused or resumed us. */
  external(playing: boolean): void;
  sleepEnded(): void;
  layerFailed(id: string, message: string): void;
  layerReady(id: string): void;
}

/** Loudness follows the square of the slider, which feels even to the ear. */
const toGain = (volume: number) => volume * volume;

/** Mixes looping layers: layer gain > mix gain > sleep gain > limiter > output. */
export class Engine {
  private context: AudioContext | null = null;
  private mix!: GainNode;
  private sleepGain!: GainNode;
  private sleepClock: ConstantSourceNode | null = null;
  private readonly layers = new Map<string, Layer>();
  private output: Output | null = null;
  private playing = false;
  private master = 1;
  private sleep: SleepTimer | null = null;
  private recovering: Promise<boolean> | null = null;
  private suspendTimer = 0;
  private mode: OutputMode;
  private readonly events: EngineEvents;

  constructor(mode: OutputMode, events: EngineEvents) {
    this.mode = mode;
    this.events = events;
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden && this.playing) void this.recover();
    });
  }

  /** Call from a tap when possible: iOS only lets sound start from one. */
  async play(): Promise<boolean> {
    this.playing = true;
    clearTimeout(this.suspendTimer);
    claimPlaybackSession();
    if (!this.context) this.build();
    // Start both before any await, while the tap still counts.
    const element = this.output!.element.play().catch(() => undefined);
    const running = await this.recover();
    await element;
    return running;
  }

  pause(): void {
    this.playing = false;
    const context = this.context;
    if (!context) return;
    this.ramp(this.mix.gain, 0);
    this.output!.element.pause();
    // Timers can stall in the background; silence above does not depend on this.
    this.suspendTimer = window.setTimeout(() => {
      if (!this.playing) void context.suspend().catch(() => undefined);
    }, RAMP * 1000 + 100);
  }

  setMaster(volume: number): void {
    this.master = volume;
    if (this.context && this.playing) this.ramp(this.mix.gain, toGain(volume));
  }

  setLayers(layers: Layers): void {
    for (const [id, layer] of this.layers) if (!(id in layers)) this.removeLayer(id, layer);
    for (const [id, volume] of Object.entries(layers)) {
      const layer = this.layers.get(id);
      if (!layer) this.addLayer(id, volume);
      else if (layer.volume !== volume) {
        layer.volume = volume;
        if (layer.gain) this.ramp(layer.gain.gain, toGain(volume));
      }
    }
  }

  setSleep(sleep: SleepTimer | null): void {
    this.sleep = sleep;
    this.applySleep();
  }

  setMode(mode: OutputMode): void {
    if (mode === this.mode) return;
    this.mode = mode;
    if (this.context) this.build();
    if (this.playing) void this.play();
  }

  /** Gets a stopped context going again, replacing it if iOS left it stuck. */
  private recover(): Promise<boolean> {
    return (this.recovering ??= this.tryResume().finally(() => (this.recovering = null)));
  }

  private async tryResume(): Promise<boolean> {
    if (!(await this.resumeContext())) {
      // WebKit bug 291892: resume() can hang for good after the app was in the
      // background. A new context works, so rebuild around the same buffers.
      this.build();
      await this.resumeContext();
    }
    const running = this.context!.state === 'running';
    if (this.playing) {
      this.ramp(this.mix.gain, toGain(this.master));
      this.applySleep();
      if (running && this.output!.element.paused) await this.output!.element.play().catch(() => undefined);
    }
    this.events.needsTap(this.playing && !running);
    return running;
  }

  private async resumeContext(): Promise<boolean> {
    const context = this.context!;
    if (context.state === 'running') return true;
    const timeout = new Promise((resolve) => setTimeout(resolve, RESUME_TIMEOUT));
    await Promise.race([context.resume().catch(() => undefined), timeout]);
    // resume() above can change the state, which TypeScript cannot see.
    return (context.state as AudioContextState) === 'running';
  }

  private build(): void {
    const old = this.context;
    if (old) {
      old.onstatechange = null;
      void old.close().catch(() => undefined);
    }
    const context = new AudioContext({ latencyHint: 'playback' });
    this.context = context;
    this.mix = new GainNode(context, { gain: 0 });
    this.sleepGain = new GainNode(context);
    this.sleepClock = null;
    const limiter = new DynamicsCompressorNode(context, { threshold: -4, knee: 0, ratio: 20, attack: 0.003, release: 0.25 });
    this.mix.connect(this.sleepGain).connect(limiter);
    this.output ??= this.createOutput();
    this.output.connect(limiter, this.mode);
    context.onstatechange = () => {
      if (this.playing && context.state !== 'running' && !document.hidden) void this.recover();
    };
    for (const layer of this.layers.values()) {
      layer.gain = layer.source = null;
      this.startLayer(layer);
    }
  }

  private createOutput(): Output {
    const output = new Output();
    // iOS pauses the element for a call or when headphones disconnect.
    output.element.addEventListener('pause', () => {
      if (this.playing && !this.recovering && output.element.paused) this.events.external(false);
    });
    output.element.addEventListener('play', () => {
      if (!this.playing) this.events.external(true);
    });
    return output;
  }

  private addLayer(id: string, volume: number): void {
    const layer: Layer = { volume, loop: null, gain: null, source: null };
    this.layers.set(id, layer);
    // Offline contexts decode without a tap, so mixes can load ahead of time.
    loadLoop(id, new OfflineAudioContext(2, 1, 44100)).then(
      (loop) => {
        if (this.layers.get(id) !== layer) return;
        layer.loop = loop;
        this.startLayer(layer);
        this.events.layerReady(id);
      },
      (error: unknown) => {
        if (this.layers.get(id) !== layer) return;
        this.layers.delete(id);
        this.events.layerFailed(id, error instanceof Error ? error.message : 'Could not load this sound');
      },
    );
  }

  private startLayer(layer: Layer): void {
    if (!this.context || !layer.loop) return;
    const { buffer, loopStart, loopEnd } = layer.loop;
    layer.gain = new GainNode(this.context, { gain: 0 });
    layer.source = new AudioBufferSourceNode(this.context, { buffer, loop: true, loopStart, loopEnd });
    layer.source.connect(layer.gain).connect(this.mix);
    // Start at a random point so the same mix does not always open the same way.
    layer.source.start(0, loopStart + Math.random() * (loopEnd - loopStart));
    this.ramp(layer.gain.gain, toGain(layer.volume));
  }

  private removeLayer(id: string, layer: Layer): void {
    this.layers.delete(id);
    if (!layer.gain || !layer.source || !this.context) return;
    this.ramp(layer.gain.gain, 0);
    layer.source.stop(this.context.currentTime + RAMP * 2);
  }

  /**
   * Schedules the fade on the audio clock, so it happens on time even while
   * iOS throttles timers behind a locked screen.
   */
  private applySleep(): void {
    const context = this.context;
    if (!context) return;
    if (this.sleepClock) {
      this.sleepClock.onended = null;
      this.sleepClock.stop();
      this.sleepClock.disconnect();
      this.sleepClock = null;
    }
    const gain = this.sleepGain.gain;
    const now = context.currentTime;
    const level = gain.value;
    gain.cancelScheduledValues(0);
    if (!this.sleep) {
      gain.setValueAtTime(level, now);
      // After a sleep fade, wait for the mix to go quiet before resetting.
      gain.setTargetAtTime(1, this.playing ? now : now + RAMP * 2, RAMP / 3);
      return;
    }
    const plan = planFade(this.sleep, Date.now());
    gain.setValueAtTime(plan.level, now);
    gain.setValueCurveAtTime(plan.curve, now + plan.startIn + 0.01, plan.duration);
    this.sleepClock = new ConstantSourceNode(context, { offset: 0 });
    this.sleepClock.connect(this.mix);
    this.sleepClock.onended = () => this.events.sleepEnded();
    this.sleepClock.start();
    this.sleepClock.stop(now + plan.startIn + plan.duration + 0.1);
  }

  private ramp(param: AudioParam, value: number): void {
    const now = this.context!.currentTime;
    param.cancelScheduledValues(now);
    param.setTargetAtTime(value, now, RAMP / 4);
  }
}
