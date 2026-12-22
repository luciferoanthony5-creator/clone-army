// Checks exact pinned tool binaries without relying on Rokit's home resolution.
import { execFileSync, spawnSync } from 'node:child_process';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const rokit = execFileSync('where.exe', ['rokit'], { encoding: 'utf8' }).trim().split(/\r?\n/)[0];
const storage = join(dirname(dirname(rokit)), 'tool-storage');
const commands = [
  ['johnnymorganz/stylua/2.6.0/stylua.exe', ['--check', 'src']],
  ['kampfkarren/selene/0.32.0/selene.exe', ['src']],
];
for (const [binary, args] of commands) {
  const result = spawnSync(join(storage, binary), args, { cwd: root, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}
console.log('Formatting and lint passed. Rule tests: node scripts/st.js lua Edit scripts/test.luau');
