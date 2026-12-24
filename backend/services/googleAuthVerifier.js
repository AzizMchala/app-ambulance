const { ApiError } = require('../middlewares/errorHandler');

function isAudienceAllowed(aud) {
  const allowed = (process.env.GOOGLE_CLIENT_ID || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  if (allowed.length === 0) return true;
  return allowed.includes(String(aud || '').trim());
}

/**
 * Vérifie un `idToken` (ou à défaut `accessToken`) Google auprès des endpoints officiels Google.
 */
async function defaultVerifyGoogleCredential({ idToken, accessToken }) {
  if (idToken) {
    const url = `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`;
    const response = await fetch(url);
    if (!response.ok) {
      throw new ApiError(401, 'GOOGLE_AUTH_FAILED', 'Jeton Google invalide ou expiré.');
    }
    const payload = await response.json();
    const verified = payload.email_verified === true || payload.email_verified === 'true';
    if (!payload.sub || !payload.email || !verified) {
      throw new ApiError(401, 'GOOGLE_AUTH_FAILED', 'Adresse e-mail Google non vérifiée.');
    }
    if (!isAudienceAllowed(payload.aud)) {
      throw new ApiError(401, 'GOOGLE_AUTH_FAILED', 'Application Google non autorisée.');
    }
    return {
      sub: String(payload.sub),
      email: String(payload.email).trim().toLowerCase(),
      name: payload.name ? String(payload.name).trim() : null,
      picture: payload.picture ? String(payload.picture).trim() : null
    };
  }

  if (accessToken) {
    const response = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
      headers: { Authorization: `Bearer ${accessToken}` }
    });
    if (!response.ok) {
      throw new ApiError(401, 'GOOGLE_AUTH_FAILED', 'Session Google invalide ou expirée.');
    }
    const payload = await response.json();
    const verified = payload.email_verified === true || payload.email_verified === 'true';
    if (!payload.sub || !payload.email || !verified) {
      throw new ApiError(401, 'GOOGLE_AUTH_FAILED', 'Adresse e-mail Google non vérifiée.');
    }
    return {
      sub: String(payload.sub),
      email: String(payload.email).trim().toLowerCase(),
      name: payload.name ? String(payload.name).trim() : null,
      picture: payload.picture ? String(payload.picture).trim() : null
    };
  }

  throw ApiError.validation({ idToken: 'Jeton Google requis.' });
}

let customVerifier = null;

exports.verifyGoogleCredential = async (credentials) => {
  if (customVerifier) {
    return customVerifier(credentials);
  }
  return defaultVerifyGoogleCredential(credentials);
};

exports.setGoogleVerifierForTest = (fn) => {
  customVerifier = fn;
};
