const express = require('express');
const sos = require('../controllers/sosController');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');
const recordId = require('../middlewares/recordId');

const patient = express.Router();
patient.use(requireAuth, requireRole('PATIENT'));
patient.param('id', recordId);
patient.get('/available-ambulances', sos.availableAmbulances);
patient.post('/', sos.create);
patient.get('/', sos.list);
patient.get('/:id', sos.get);
patient.get('/:id/status', sos.status);
patient.get('/:id/history', sos.history);
patient.post('/:id/cancel', sos.cancel);

const responder = express.Router();
responder.use(requireAuth, requireRole('RESPONDER', 'ADMIN'));
responder.param('id', recordId);
responder.get('/', sos.queue);
responder.get('/:id', sos.detail);
responder.get('/:id/history', sos.detailHistory);
responder.patch('/:id/status', sos.decide);

module.exports = { patient, responder };
