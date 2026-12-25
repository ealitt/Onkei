import { render } from 'preact';
import { startLibrary } from './state/library.ts';
import { startMediaSession } from './state/media-session.ts';
import { startRemote } from './state/remote.ts';
import { App } from './ui/App.tsx';
import './ui/styles.css';

render(<App />, document.getElementById('app')!);
startMediaSession();
void startLibrary();
void startRemote();
if (import.meta.env.PROD) void navigator.serviceWorker?.register('/sw.js');
