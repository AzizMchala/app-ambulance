const express = require('express');
const cors = require('cors');
const morgan = require('morgan');

const authRoutes = require('./routes/authRoutes');
const reminderRoutes = require('./routes/reminderRoutes');
const { errorHandler } = require('./middlewares/errorHandler');

const app = express();

app.use(cors());
app.use(express.json());
if (process.env.NODE_ENV !== 'test') {
  app.use(morgan('dev'));
}

app.get('/actuator/health', (req, res) => {
  res.status(200).json({ status: 'UP' });
});

app.use('/api/auth', authRoutes);
app.use('/api/reminders', reminderRoutes);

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
