const mongoose = require('mongoose');
const EmergencyContact = require('../models/EmergencyContact');
const { ApiError } = require('../middlewares/errorHandler');

function normalizeNullable(value) {
  if (value === undefined || value === null) return null;
  const trimmed = String(value).trim();
  return trimmed.length === 0 ? null : trimmed;
}

function formatContact(contact) {
  return {
    id: String(contact._id),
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
  if (!mongoose.Types.ObjectId.isValid(contactId)) {
    throw ApiError.notFound('CONTACT_NOT_FOUND', 'Contact d\'urgence introuvable.');
  }
  const contact = await EmergencyContact.findById(contactId);
  if (!contact) {
    throw ApiError.notFound('CONTACT_NOT_FOUND', 'Contact d\'urgence introuvable.');
  }
  if (String(contact.patientId) !== String(patientId)) {
    throw ApiError.forbidden('FORBIDDEN', 'Vous n\'avez pas accès à ce contact d\'urgence.');
  }
  return contact;
}

exports.listContacts = async (req, res, next) => {
  try {
    const items = await EmergencyContact.find({ patientId: req.user._id })
      .sort({ isPrimary: -1, createdAt: 1, _id: 1 });
    return res.status(200).json(items.map(formatContact));
  } catch (error) {
    return next(error);
  }
};

exports.createContact = async (req, res, next) => {
  try {
    const data = validateContactBody(req.body || {});
    if (data.isPrimary) {
      await EmergencyContact.updateMany(
        { patientId: req.user._id, isPrimary: true },
        { $set: { isPrimary: false } }
      );
    }
    const created = await EmergencyContact.create({
      patientId: req.user._id,
      ...data
    });
    return res.status(201).json(formatContact(created));
  } catch (error) {
    return next(error);
  }
};

exports.updateContact = async (req, res, next) => {
  try {
    const data = validateContactBody(req.body || {});
    const contact = await findOwnedContact(req.user._id, req.params.id);

    if (data.isPrimary && !contact.isPrimary) {
      await EmergencyContact.updateMany(
        { patientId: req.user._id, isPrimary: true },
        { $set: { isPrimary: false } }
      );
    }

    contact.fullName = data.fullName;
    contact.relationship = data.relationship;
    contact.phone = data.phone;
    contact.isPrimary = data.isPrimary;
    await contact.save();

    return res.status(200).json(formatContact(contact));
  } catch (error) {
    return next(error);
  }
};

exports.deleteContact = async (req, res, next) => {
  try {
    const contact = await findOwnedContact(req.user._id, req.params.id);
    await contact.deleteOne();
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
};
