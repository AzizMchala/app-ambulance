const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const { rateLimit } = require('express-rate-limit');
const morgan = require('morgan');
const path = require('path');
const fs = require('fs');

const authRoutes = require('./routes/authRoutes');
const profileRoutes = require('./routes/profileRoutes');
const emergencyContactRoutes = require('./routes/emergencyContactRoutes');
const triageRoutes = require('./routes/triageRoutes');
const adminRoutes = require('./routes/adminRoutes');
const ambulanceRoutes = require('./routes/ambulanceRoutes');
const missionRoutes = require('./routes/missionRoutes');
const reminderRoutes = require('./routes/reminderRoutes');
const sosRoutes = require('./routes/sosRoutes');
const fleetRoutes = require('./routes/fleetRoutes');
const appointmentRoutes = require('./routes/appointmentRoutes');
const notificationRoutes = require('./routes/notificationRoutes');
const crewRoutes = require('./routes/crewRoutes');
const { ApiError, errorHandler } = require('./middlewares/errorHandler');

const app = express();

const uploadsDir = path.join(__dirname, 'public', 'uploads');
if (!fs.existsSync(uploadsDir)) {
  fs.mkdirSync(uploadsDir, { recursive: true });
}

// Derrière un proxy HTTPS (TRUST_PROXY=1), l'adresse réelle du client vient de l'en-tête du proxy.
if (process.env.TRUST_PROXY) app.set('trust proxy', Number(process.env.TRUST_PROXY));
app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
if (process.env.NODE_ENV !== 'test') {
  app.use(morgan('dev'));
}
app.use(express.static(path.join(__dirname, 'public')));

app.get('/actuator/health', (req, res) => {
  res.status(200).json({ status: 'UP' });
});

// Freine les essais de mots de passe et de codes, sans gêner un usage normal.
const authLimiter = rateLimit({
  windowMs: 60_000,
  limit: 30,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  skip: (req) => process.env.NODE_ENV === 'test' || req.method === 'GET',
  handler: (req, res, next) => next(new ApiError(429, 'TOO_MANY_ATTEMPTS', 'Trop de tentatives. Réessayez dans une minute.'))
});

app.use('/api/auth', authLimiter, authRoutes);
app.use('/api/profile', profileRoutes);
app.use('/api/emergency-contacts', emergencyContactRoutes);
app.use('/api/triage', triageRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/ambulances', ambulanceRoutes, crewRoutes.ambulanceCrew);
app.use('/api/missions', missionRoutes);
app.use('/api/reminders', reminderRoutes);
app.use('/api/sos', sosRoutes.patient);
app.use('/api/responder/sos', sosRoutes.responder);
app.use('/api/fleet', fleetRoutes);
app.use('/api/appointments', appointmentRoutes.patient);
app.use('/api/responder/appointments', appointmentRoutes.responder);
app.use('/api/hospitals', appointmentRoutes.hospitals);
app.use('/api/notifications', notificationRoutes);
app.use('/api/crew-members', crewRoutes.members);
app.use('/api/reports', crewRoutes.reports);

app.use((req, res) => {
  res.status(404).json({
    status: 404,
    code: 'NOT_FOUND',
    message: 'Ressource introuvable.',
    path: req.originalUrl,
    timestamp: new Date().toISOString(),
    fields: {},
    details: {}
  });
});

app.use(errorHandler);

module.exports = app;
