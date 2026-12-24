const nodemailer = require('nodemailer');
const { ApiError } = require('../middlewares/errorHandler');

let cachedEtherealAccount = null;

async function resolveTransport() {
  const gmailUser = (process.env.GMAIL_USER || '').trim();
  const gmailPass = (process.env.GMAIL_APP_PASSWORD || '').replace(/\s+/g, '');
  if (gmailUser && gmailPass) {
    return {
      transporter: nodemailer.createTransport({
        service: 'gmail',
        auth: { user: gmailUser, pass: gmailPass }
      }),
      from: (process.env.SMTP_FROM || gmailUser).trim(),
      deliveryMode: 'smtp',
      isTestPreview: false
    };
  }

  const smtpHost = (process.env.SMTP_HOST || '').trim();
  const smtpUser = (process.env.SMTP_USER || '').trim();
  const smtpPass = (process.env.SMTP_PASS || '').trim();
  if (smtpHost && smtpUser && smtpPass) {
    const port = Number(process.env.SMTP_PORT || 587);
    const secure = String(process.env.SMTP_SECURE || (port === 465 ? 'true' : 'false')) === 'true';
    return {
      transporter: nodemailer.createTransport({
        host: smtpHost,
        port,
        secure,
        auth: { user: smtpUser, pass: smtpPass }
      }),
      from: (process.env.SMTP_FROM || smtpUser).trim(),
      deliveryMode: 'smtp',
      isTestPreview: false
    };
  }

  if (process.env.NODE_ENV === 'production') {
    throw new ApiError(
      503,
      'SMTP_NOT_CONFIGURED',
      'Service d’envoi e-mail non configuré sur le serveur.'
    );
  }

  // En développement sans identifiants Gmail/SMTP dans .env : relais SMTP Ethereal réel.
  if (!cachedEtherealAccount) {
    try {
      cachedEtherealAccount = await nodemailer.createTestAccount();
    } catch {
      throw new ApiError(
        503,
        'SMTP_NOT_CONFIGURED',
        'Ajoutez GMAIL_USER + GMAIL_APP_PASSWORD (ou SMTP_*) dans backend/.env pour envoyer des e-mails.'
      );
    }
  }

  return {
    transporter: nodemailer.createTransport({
      host: cachedEtherealAccount.smtp.host,
      port: cachedEtherealAccount.smtp.port,
      secure: cachedEtherealAccount.smtp.secure,
      auth: {
        user: cachedEtherealAccount.user,
        pass: cachedEtherealAccount.pass
      }
    }),
    from: `"NAJD'ALERTE" <${cachedEtherealAccount.user}>`,
    deliveryMode: 'ethereal_preview',
    isTestPreview: true
  };
}

async function defaultSendPasswordResetEmail({ to, fullName, code }) {
  const { transporter, from, deliveryMode, isTestPreview } = await resolveTransport();
  const safeName = fullName || 'Patient';

  const info = await transporter.sendMail({
    from: from.includes('<') ? from : `"NAJD'ALERTE" <${from}>`,
    to,
    subject: "NAJD'ALERTE — Code de réinitialisation du mot de passe",
    text: `Bonjour ${safeName},\n\nVoici votre code de réinitialisation NAJD'ALERTE (valide 15 minutes) : ${code}\n\nSi vous n'êtes pas à l'origine de cette demande, ignorez cet e-mail.`,
    html: `
      <div style="font-family: Arial, sans-serif; max-width: 520px; margin: 0 auto; padding: 24px; border: 1px solid #f0e4e1; border-radius: 16px;">
        <h2 style="color: #EF533B; margin-top: 0;">NAJD'ALERTE — Réinitialisation</h2>
        <p>Bonjour <strong>${safeName}</strong>,</p>
        <p>Utilisez le code ci-dessous dans l'application pour choisir un nouveau mot de passe (valide <strong>15 minutes</strong>) :</p>
        <div style="font-size: 28px; font-weight: bold; letter-spacing: 6px; text-align: center; padding: 14px; background: #FFF2EE; color: #222222; border-radius: 12px; margin: 20px 0;">
          ${code}
        </div>
        <p style="color: #6B7280; font-size: 13px;">Si vous n'avez pas demandé cette réinitialisation, vous pouvez ignorer ce message.</p>
      </div>
    `
  });

  const previewUrl = isTestPreview ? nodemailer.getTestMessageUrl(info) || null : null;
  if (previewUrl) {
    console.log(`[MAILER DEV PREVIEW] Pour ${to} -> ${previewUrl}`);
  }
  return { deliveryMode, previewUrl };
}

let customMailer = null;

exports.sendPasswordResetEmail = async (payload) => {
  if (customMailer) {
    return customMailer(payload);
  }
  return defaultSendPasswordResetEmail(payload);
};

exports.setMailerForTest = (fn) => {
  customMailer = fn;
};
