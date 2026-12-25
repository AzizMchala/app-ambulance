const { sequelize } = require('../config/database');
const EmergencyContact = require('../models/EmergencyContact');
const { ApiError } = require('../middlewares/errorHandler');
const { isRecordId } = require('../utils/ids');

function normalizeNullable(value) {
  if (value === undefined || value === null) return null;
  const trimmed = String(value).trim();
  return trimmed.length === 0 ? null : trimmed;
}

function formatContact(contact) {
  return {
    id: String(contact.id),
    fullName: contact.fullName,
    relationship: contact.relationship ?? null,
    phone: contact.phone,
    isPrimary: Boolean(contact.isPrimary),
    createdAt: contact.createdAt ? contact.createdAt.toISOString() : new Date().toISOString()
  };
}

function validateContactBody(body) {
  const fields = {};
  const cleanName = typeof body.fullName === 'string' ? body.fullName.trim() : '';
  if (cleanName.length < 2 || cleanName.length > 120) {
    fields.fullName = 'Le nom du contact doit contenir entre 2 et 120 caractères.';
  }

  const cleanRelationship = normalizeNullable(body.relationship);
  if (cleanRelationship !== null && cleanRelationship.length > 40) {
    fields.relationship = 'Le lien de parenté ne peut pas dépasser 40 caractères.';
  }

  const cleanPhone = typeof body.phone === 'string' ? body.phone.trim() : '';
  if (cleanPhone.length === 0 || cleanPhone.length > 30) {
    fields.phone = 'Le numéro de téléphone est obligatoire (30 caractères max).';
  }

  if (Object.keys(fields).length > 0) {
    throw ApiError.validation(fields);
  }

  return {
    fullName: cleanName,
    relationship: cleanRelationship,
    phone: cleanPhone,
    isPrimary: Boolean(body.isPrimary)
  };
}

async function findOwnedContact(patientId, contactId) {
  if (!isRecordId(contactId)) {
    throw ApiError.notFound('CONTACT_NOT_FOUND', 'Contact d\'urgence introuvable.');
  }
  const contact = await EmergencyContact.findByPk(contactId);
  if (!contact) {
    throw ApiError.notFound('CONTACT_NOT_FOUND', 'Contact d\'urgence introuvable.');
  }
  if (String(contact.patientId) !== String(patientId)) {
    throw ApiError.forbidden('FORBIDDEN', 'Vous n\'avez pas accès à ce contact d\'urgence.');
  }
  return contact;
}

/** Un seul contact principal : l'ancien cède sa place dans la même transaction. */
function releasePrimary(patientId, transaction) {
  return EmergencyContact.update({ isPrimary: false }, { where: { patientId, isPrimary: true }, transaction });
}

exports.listContacts = async (req, res, next) => {
  try {
    const items = await EmergencyContact.findAll({
      where: { patientId: req.user.id },
      order: [['isPrimary', 'DESC'], ['createdAt', 'ASC'], ['id', 'ASC']]
    });
    return res.status(200).json(items.map(formatContact));
  } catch (error) {
    return next(error);
  }
};

exports.createContact = async (req, res, next) => {
  try {
    const data = validateContactBody(req.body || {});
    const created = await sequelize.transaction(async (transaction) => {
      if (data.isPrimary) await releasePrimary(req.user.id, transaction);
      return EmergencyContact.create({ patientId: req.user.id, ...data }, { transaction });
    });
    return res.status(201).json(formatContact(created));
  } catch (error) {
    return next(error);
  }
};

exports.updateContact = async (req, res, next) => {
  try {
    const data = validateContactBody(req.body || {});
    const contact = await findOwnedContact(req.user.id, req.params.id);

    await sequelize.transaction(async (transaction) => {
      if (data.isPrimary && !contact.isPrimary) await releasePrimary(req.user.id, transaction);
      await contact.update(data, { transaction });
    });

    return res.status(200).json(formatContact(contact));
  } catch (error) {
    return next(error);
  }
};

exports.deleteContact = async (req, res, next) => {
  try {
    const contact = await findOwnedContact(req.user.id, req.params.id);
    await contact.destroy();
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
};
