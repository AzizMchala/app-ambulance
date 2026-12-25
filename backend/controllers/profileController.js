const { sequelize } = require('../config/database');
const PatientProfile = require('../models/PatientProfile');
const { GENDERS, BLOOD_TYPES } = PatientProfile;
const { ApiError } = require('../middlewares/errorHandler');

function normalizeNullable(value) {
  if (value === undefined || value === null) return null;
  const trimmed = String(value).trim();
  return trimmed.length === 0 ? null : trimmed;
}

function formatDateOnly(date) {
  if (!date) return null;
  const d = new Date(date);
  if (Number.isNaN(d.getTime())) return null;
  return d.toISOString().slice(0, 10);
}

function formatProfile(user, profile) {
  if (!profile) {
    return {
      id: String(user.id),
      fullName: user.fullName,
      email: user.email,
      phone: user.phone ?? null,
      avatarUrl: user.avatarUrl ?? null,
      dateOfBirth: null,
      gender: null,
      address: null,
      city: null,
      bloodType: null,
      allergies: null,
      medicalNotes: null,
      updatedAt: user.updatedAt ? user.updatedAt.toISOString() : null
    };
  }
  return {
    id: String(user.id),
    fullName: user.fullName,
    email: user.email,
    phone: user.phone ?? null,
    avatarUrl: user.avatarUrl ?? null,
    dateOfBirth: formatDateOnly(profile.dateOfBirth),
    gender: profile.gender ?? null,
    address: profile.address ?? null,
    city: profile.city ?? null,
    bloodType: profile.bloodType ?? null,
    allergies: profile.allergies ?? null,
    medicalNotes: profile.medicalNotes ?? null,
    updatedAt: profile.updatedAt ? profile.updatedAt.toISOString() : null
  };
}

exports.getProfile = async (req, res, next) => {
  try {
    const profile = await PatientProfile.findOne({ where: { userId: req.user.id } });
    return res.status(200).json(formatProfile(req.user, profile));
  } catch (error) {
    return next(error);
  }
};

exports.updateProfile = async (req, res, next) => {
  try {
    const body = req.body || {};
    const fields = {};

    const cleanName = typeof body.fullName === 'string' ? body.fullName.trim() : '';
    if (cleanName.length < 2 || cleanName.length > 120) {
      fields.fullName = 'Le nom complet doit contenir entre 2 et 120 caractères.';
    }

    const cleanPhone = normalizeNullable(body.phone);
    if (cleanPhone !== null && cleanPhone.length > 30) {
      fields.phone = 'Le téléphone ne peut pas dépasser 30 caractères.';
    }

    let parsedDob = null;
    if (body.dateOfBirth !== undefined && body.dateOfBirth !== null && String(body.dateOfBirth).trim() !== '') {
      const candidate = new Date(body.dateOfBirth);
      const todayEnd = new Date();
      todayEnd.setUTCHours(0, 0, 0, 0);
      if (Number.isNaN(candidate.getTime()) || candidate >= todayEnd) {
        fields.dateOfBirth = 'La date de naissance doit être passée et valide.';
      } else {
        parsedDob = candidate.toISOString().slice(0, 10);
      }
    }

    const cleanGender = normalizeNullable(body.gender);
    if (cleanGender !== null && !GENDERS.includes(cleanGender)) {
      fields.gender = 'Genre invalide (FEMALE, MALE, OTHER).';
    }

    const cleanAddress = normalizeNullable(body.address);
    if (cleanAddress !== null && cleanAddress.length > 255) {
      fields.address = 'L\'adresse ne peut pas dépasser 255 caractères.';
    }

    const cleanCity = normalizeNullable(body.city);
    if (cleanCity !== null && cleanCity.length > 80) {
      fields.city = 'La ville ne peut pas dépasser 80 caractères.';
    }

    const cleanBlood = normalizeNullable(body.bloodType);
    if (cleanBlood !== null && !BLOOD_TYPES.includes(cleanBlood)) {
      fields.bloodType = 'Groupe sanguin invalide.';
    }

    const cleanAllergies = normalizeNullable(body.allergies);
    if (cleanAllergies !== null && cleanAllergies.length > 500) {
      fields.allergies = 'Les allergies ne peuvent pas dépasser 500 caractères.';
    }

    const cleanNotes = normalizeNullable(body.medicalNotes);
    if (cleanNotes !== null && cleanNotes.length > 1000) {
      fields.medicalNotes = 'Les notes médicales ne peuvent pas dépasser 1000 caractères.';
    }

    if (Object.keys(fields).length > 0) {
      throw ApiError.validation(fields);
    }

    req.user.fullName = cleanName;
    req.user.phone = cleanPhone;
    const profile = await sequelize.transaction(async (transaction) => {
      await req.user.save({ transaction });
      const [saved] = await PatientProfile.upsert(
        {
          userId: req.user.id,
          dateOfBirth: parsedDob,
          gender: cleanGender,
          address: cleanAddress,
          city: cleanCity,
          bloodType: cleanBlood,
          allergies: cleanAllergies,
          medicalNotes: cleanNotes
        },
        { conflictFields: ['user_id'], transaction }
      );
      return saved;
    });

    return res.status(200).json(formatProfile(req.user, profile));
  } catch (error) {
    return next(error);
  }
};

exports.uploadAvatar = async (req, res, next) => {
  try {
    if (!req.file) {
      throw ApiError.validation({ avatar: 'Une image est requise.' });
    }
    req.user.avatarUrl = `/uploads/${req.file.filename}`;
    await req.user.save();

    const profile = await PatientProfile.findOne({ where: { userId: req.user.id } });
    return res.status(200).json(formatProfile(req.user, profile));
  } catch (error) {
    return next(error);
  }
};
