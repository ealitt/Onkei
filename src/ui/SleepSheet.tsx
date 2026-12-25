import { fadeMinutes, setSleep, sleep, sleepMinutes, startSleep } from '../state/player.ts';
import { Sheet } from './Sheet.tsx';
import { strings } from './strings.ts';

const STOPS = [15, 30, 45, 60, 90, 120, 240, 480];
const FADES = [1, 5, 10, 15, 30];

interface ChoiceProps {
  legend: string;
  options: number[];
  value: number;
  onPick: (value: number) => void;
}

export function Choice({ legend, options, value, onPick }: ChoiceProps) {
  return (
    <fieldset>
      <legend>{legend}</legend>
      <div class="chips">
        {options.map((option) => (
          <label key={option} class="chip">
            <input type="radio" name={legend} checked={option === value} onChange={() => onPick(option)} />
            <span>{strings.minutes(option)}</span>
          </label>
        ))}
      </div>
    </fieldset>
  );
}

export const clock = (time: number) => new Date(time).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });

export function SleepSheet({ onClose }: { onClose: () => void }) {
  const fades = FADES.filter((fade) => fade <= sleepMinutes.value);
  const fade = Math.min(fadeMinutes.value, sleepMinutes.value);
  const start = () => {
    startSleep(sleepMinutes.value, fade);
    onClose();
  };
  return (
    <Sheet title={strings.sleepTimer} onClose={onClose}>
      {sleep.value && <p>{strings.stopsAt(clock(sleep.value.endsAt), strings.minutes(sleep.value.fadeMs / 60_000))}</p>}
      <Choice legend={strings.sleepAfter} options={STOPS} value={sleepMinutes.value} onPick={(value) => (sleepMinutes.value = value)} />
      <Choice legend={strings.fadeOver} options={fades} value={fade} onPick={(value) => (fadeMinutes.value = value)} />
      <button type="button" class="primary wide" onClick={start}>{strings.startTimer}</button>
      {sleep.value && <button type="button" class="wide" onClick={() => setSleep(null)}>{strings.cancelTimer}</button>}
    </Sheet>
  );
}
