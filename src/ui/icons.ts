import {
  AudioLines, AudioWaveform, Bird, CloudLightning, CloudRain, Droplets, Fan, FlameKindling, Mountain, MoonStar,
  Music, Radio, Waves, Wind, type LucideIcon,
} from 'lucide-preact';

const ICONS: Record<string, LucideIcon> = {
  white: Radio, pink: AudioLines, brown: AudioWaveform, fan: Fan,
  rain: CloudRain, thunder: CloudLightning, campfire: FlameKindling,
  beach: Waves, ocean: Mountain, stream: Droplets, waterfall: Droplets,
  birds: Bird, crickets: MoonStar, wind: Wind,
};

export const iconFor = (id: string): LucideIcon => ICONS[id] ?? Music;
