const { Sequelize, QueryTypes } = require('sequelize');
const pg = require('pg');

// BIGINT (identifiants, COUNT) en nombre JavaScript et DATE en texte AAAA-MM-JJ, sans décalage horaire.
pg.types.setTypeParser(20, (value) => Number.parseInt(value, 10));
pg.types.setTypeParser(1082, (value) => value);
pg.defaults.parseInt8 = true;

const DEFAULT_URL = 'postgres://urgences:urgences@127.0.0.1:5432/urgences_medicales';

const sequelize = new Sequelize(process.env.DATABASE_URL || DEFAULT_URL, {
  dialect: 'postgres',
  dialectModule: pg,
  logging: false,
  timezone: '+00:00',
  pool: { max: Number(process.env.DATABASE_POOL_MAX) || 10, idle: 10_000 },
  dialectOptions: process.env.DATABASE_SSL === 'true' ? { ssl: { require: true } } : {},
  define: { underscored: true, timestamps: true }
});

/** Lignes d'une requête SQL paramétrée ($1, $2…). Jamais de valeur concaténée dans le texte SQL. */
async function rows(sql, bind = [], transaction = undefined) {
  return sequelize.query(sql, { bind, transaction, type: QueryTypes.SELECT });
}

async function row(sql, bind = [], transaction = undefined) {
  return (await rows(sql, bind, transaction))[0] ?? null;
}

module.exports = { sequelize, rows, row, transaction: (work) => sequelize.transaction(work) };
