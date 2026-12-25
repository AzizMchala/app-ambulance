const express = require('express');
const cors = require('cors');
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
const { errorHandler } = require('./middlewares/errorHandler');

const app = express();

const uploadsDir = path.join(__dirname, 'public', 'uploads');
if (!fs.existsSync(uploadsDir)) {
  fs.mkdirSync(uploadsDir, { recursive: true });
}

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

app.use('/api/auth', authRoutes);
app.use('/api/profile', profileRoutes);
app.use('/api/emergency-contacts', emergencyContactRoutes);
app.use('/api/triage', triageRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/ambulances', ambulanceRoutes);
app.use('/api/missions', missionRoutes);
app.use('/api/reminders', reminderRoutes);
app.use('/api/sos', sosRoutes.patient);
app.use('/api/responder/sos', sosRoutes.responder);
app.use('/api/fleet', fleetRoutes);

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
