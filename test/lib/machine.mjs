// The browser and the Node 20 tests use Vite to load the TypeScript CPU.
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const app = createRequire(new URL('../../app/package.json', import.meta.url));
const { runnerImport } = await import(pathToFileURL(app.resolve('vite')));
const entry = fileURLToPath(new URL('../../src/machine/machine.mjs', import.meta.url));
const { module: machine } = await runnerImport(entry, { configFile: false });
export const { Machine, symbolsFromD8 } = machine;
