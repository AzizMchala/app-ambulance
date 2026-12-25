// Lance la suite sur un PostgreSQL jetable. TEST_DATABASE_URL permet d'utiliser un serveur existant.
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { startEmbeddedPostgres } = require('./embedded-postgres');

async function main() {
  let stop = async () => {};
  let url = process.env.TEST_DATABASE_URL;
  if (!url) {
    const databaseDir = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'urgences-test-')), 'postgres');
    const embedded = await startEmbeddedPostgres({ databaseDir, persistent: false });
    url = embedded.url('postgres');
    stop = () => embedded.server.stop();
  }
  const root = path.join(__dirname, '..');
  const wanted = process.argv.slice(2);
  const files = fs.readdirSync(path.join(root, 'tests'))
    .filter((name) => name.endsWith('.test.js') && (!wanted.length || wanted.some((word) => name.includes(word))))
    .map((name) => path.join('tests', name));
  const child = spawn(process.execPath, ['--test', '--test-concurrency=4', ...files], {
    cwd: root,
    stdio: 'inherit',
    env: { ...process.env, TEST_DATABASE_URL: url }
  });
  const code = await new Promise((resolve) => child.once('exit', resolve));
  await stop();
  process.exit(code ?? 1);
}

main().catch((error) => {
  console.error('Tests impossibles :', error?.message ?? error);
  process.exit(1);
});
