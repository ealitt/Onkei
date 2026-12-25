import type { ComponentChildren } from 'preact';
import { useEffect, useRef } from 'preact/hooks';
import { X } from 'lucide-preact';
import { strings } from './strings.ts';

interface Props {
  title: string;
  onClose: () => void;
  children: ComponentChildren;
}

/** A panel from the bottom of the screen. The dialog element traps focus. */
export function Sheet({ title, onClose, children }: Props) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => ref.current?.showModal(), []);
  return (
    <dialog ref={ref} class="sheet" aria-label={title} onClose={onClose}
      onClick={(event) => event.target === ref.current && ref.current?.close()}>
      <div class="sheet-body">
        <header>
          <h2>{title}</h2>
          <button type="button" class="icon" aria-label={strings.close} onClick={() => ref.current?.close()}><X aria-hidden="true" /></button>
        </header>
        {children}
      </div>
    </dialog>
  );
}
