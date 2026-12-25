import { useState } from 'preact/hooks';
import { Pencil, RefreshCw, Trash2 } from 'lucide-preact';
import { LIMITS, type Preset } from '../shared/protocol.ts';
import { activePreset, deletePreset, findSound, layers, notify, playMix, presets, renamePreset, savePreset } from '../state/player.ts';
import { Sheet } from './Sheet.tsx';
import { strings } from './strings.ts';

function PresetRow({ preset }: { preset: Preset }) {
  const rename = () => {
    const name = prompt(strings.presetName, preset.name);
    if (name) renamePreset(preset.id, name);
  };
  const update = () => confirm(strings.updatePreset(preset.name)) && savePreset(preset.name);
  const remove = () => confirm(strings.deletePreset(preset.name)) && deletePreset(preset.id);
  return (
    <li class="row" data-active={activePreset.value?.id === preset.id}>
      <button type="button" class="row-main" onClick={() => void playMix(preset.layers)}>
        <strong>{preset.name}</strong>
        <small>{Object.keys(preset.layers).map((id) => findSound(id)?.name ?? id).join(', ')}</small>
      </button>
      <button type="button" class="icon" aria-label={`${strings.update} ${preset.name}`} disabled={!Object.keys(layers.value).length} onClick={update}><RefreshCw size={18} aria-hidden="true" /></button>
      <button type="button" class="icon" aria-label={`${strings.rename} ${preset.name}`} onClick={rename}><Pencil size={18} aria-hidden="true" /></button>
      <button type="button" class="icon" aria-label={`${strings.delete} ${preset.name}`} onClick={remove}><Trash2 size={18} aria-hidden="true" /></button>
    </li>
  );
}

export function PresetsSheet({ onClose }: { onClose: () => void }) {
  const [name, setName] = useState('');
  const canSave = Object.keys(layers.value).length > 0;
  const submit = (event: Event) => {
    event.preventDefault();
    if (!name.trim()) return;
    notify(strings.presetSaved(savePreset(name).name));
    setName('');
  };
  return (
    <Sheet title={strings.presets} onClose={onClose}>
      {canSave && (
        <form class="inline" onSubmit={submit}>
          <input type="text" aria-label={strings.presetName} placeholder={strings.presetHint} maxLength={LIMITS.presetName}
            value={name} onInput={(event) => setName(event.currentTarget.value)} />
          <button type="submit" class="primary" disabled={!name.trim()}>{strings.save}</button>
        </form>
      )}
      {presets.value.length === 0 && <p class="hint">{strings.noPresets}</p>}
      <ul class="list">{presets.value.map((preset) => <PresetRow key={preset.id} preset={preset} />)}</ul>
    </Sheet>
  );
}
