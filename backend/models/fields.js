const { DataTypes } = require('sequelize');

/** Texte optionnel : espaces retirés, chaîne vide enregistrée comme absente. */
function text(name, length, options = {}) {
  return {
    type: DataTypes.STRING(length),
    ...options,
    set(value) {
      this.setDataValue(name, typeof value === 'string' ? value.trim() : value);
    }
  };
}

const id = { type: DataTypes.BIGINT, primaryKey: true, autoIncrement: true };

module.exports = { text, id };
