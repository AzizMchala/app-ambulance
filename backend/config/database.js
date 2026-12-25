const { Sequelize } = require('sequelize');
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

class Sql {
  constructor(strings, values) {
    this.strings = strings;
    this.values = values;
  }

  /** Texte avec $1, $2… et valeurs liées. Un fragment sql`…` imbriqué est aplati. */
  compile(bind = []) {
    let text = this.strings[0];
    this.values.forEach((value, index) => {
      text += value instanceof Sql ? value.compile(bind).text : `$${bind.push(value ?? null)}`;
      text += this.strings[index + 1];
    });
    return { text, bind };
  }
}

/** Requête SQL paramétrée : chaque ${valeur} devient un paramètre lié, jamais du texte SQL. */
const sql = (strings, ...values) => new Sql(strings, values);

function connection(transaction) {
  async function execute(strings, values) {
    const { text, bind } = new Sql(strings, values).compile();
    const [found, result] = await sequelize.query(text, { bind, transaction });
    return { rows: found, count: result?.rowCount ?? 0 };
  }
  return {
    transaction,
    rows: async (strings, ...values) => (await execute(strings, values)).rows,
    one: async (strings, ...values) => (await execute(strings, values)).rows[0] ?? null,
    /** Nombre de lignes modifiées. */
    run: async (strings, ...values) => (await execute(strings, values)).count
  };
}

const db = connection(undefined);

/** Exécute `work(db)` dans une transaction : tout est enregistré, ou rien. */
const inTransaction = (work) => sequelize.transaction((transaction) => work(connection(transaction)));

module.exports = { sequelize, sql, db, inTransaction };
