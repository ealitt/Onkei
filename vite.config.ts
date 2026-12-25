import { createHash } from 'node:crypto';
import { readdirSync, readFileSync } from 'node:fs';
import { defineConfig, type Plugin } from 'vite';

/** Writes sw.js with the list of files that make up this build. */
function serviceWorker(): Plugin {
  return {
    name: 'onkei-service-worker',
    apply: 'build',
    enforce: 'post',
    generateBundle(_options, bundle) {
      const built = Object.values(bundle);
      const icons = readdirSync('public/icons').map((name) => `icons/${name}`);
      const files = ['./', 'manifest.webmanifest', ...icons, ...built.map((file) => file.fileName)].filter((file) => file !== 'index.html');
      const hash = createHash('sha256');
      for (const file of built) hash.update(file.type === 'chunk' ? file.code : file.source);
      for (const file of ['manifest.webmanifest', ...icons]) hash.update(readFileSync(`public/${file}`));
      const source = readFileSync('src/sw.js', 'utf8')
        .replace('__VERSION__', hash.digest('hex').slice(0, 12))
        .replace('__FILES__', JSON.stringify(files));
      this.emitFile({ type: 'asset', fileName: 'sw.js', source });
    },
  };
}

export default defineConfig({
  // Relative paths, so one build works at a root address and in a subfolder.
  base: './',
  plugins: [serviceWorker()],
  build: { target: 'safari17', rollupOptions: { input: { app: 'index.html', lockTest: 'lock-test.html' } } },
  server: { proxy: { '/api': 'http://127.0.0.1:4173' } },
});
