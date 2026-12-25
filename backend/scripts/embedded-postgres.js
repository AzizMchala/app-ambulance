const fs = require('fs');
const net = require('net');
const path = require('path');

function freePort() {
  return new Promise((resolve, reject) => {
    const probe = net.createServer();
    probe.once('error', reject);
    probe.listen(0, '127.0.0.1', () => {
      const { port } = probe.address();
      probe.close(() => resolve(port));
    });
  });
}

/** PostgreSQL embarqué (dépendance de développement) : rien à installer sur le poste. */
async function startEmbeddedPostgres({ databaseDir, persistent, port }) {
  const { default: EmbeddedPostgres } = await import('embedded-postgres');
  const chosenPort = port ?? (await freePort());
  const server = new EmbeddedPostgres({
    databaseDir,
    user: 'postgres',
    // Serveur local de développement, à l'écoute de 127.0.0.1 seulement.
    password: 'postgres',
    port: chosenPort,
    persistent,
    autoRehydrateSymlinks: true,
    initdbFlags: ['--encoding=UTF8', '--locale=C'],
    postgresFlags: ['-c', 'listen_addresses=127.0.0.1', ...(persistent ? [] : ['-c', 'fsync=off'])],
    onLog: () => {},
    onError: (message) => {
      if (/FATAL|PANIC/.test(String(message))) console.error(String(message));
    }
  });
  if (!fs.existsSync(path.join(databaseDir, 'PG_VERSION'))) await server.initialise();
  await server.start();
  return { server, url: (name) => `postgres://postgres:postgres@127.0.0.1:${chosenPort}/${name}` };
}

module.exports = { startEmbeddedPostgres };
