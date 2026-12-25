const express = require('express');
const service = require('../services/appointmentService');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');
const recordId = require('../middlewares/recordId');

const patient = express.Router();
patient.use(requireAuth, requireRole('PATIENT'));
patient.param('id', recordId);
patient.get(['/', '/my'], async (req, res) => res.json(await service.searchMine(req.user.id, req.query)));
patient.post('/', async (req, res) => res.status(201).json(await service.create(req.user.id, req.body)));
patient.get('/modifications', async (req, res) => res.json(await service.listMyModifications(req.user.id, req.query)));
patient.get('/:id', async (req, res) => res.json(await service.getMine(req.user.id, req.params.id)));
patient.put('/:id', async (req, res) => res.json(await service.update(req.user.id, req.params.id, req.body)));
patient.post('/:id/cancel', async (req, res) => res.json(await service.cancel(req.user.id, req.params.id)));
patient.post('/:id/modifications', async (req, res) =>
  res.status(201).json(await service.requestModification(req.user.id, req.params.id, req.body)));

const hospitals = express.Router();
hospitals.use(requireAuth);
hospitals.param('id', recordId);
hospitals.get('/', async (req, res) => res.json(await service.listHospitals()));
hospitals.get('/:id/slots', async (req, res) => res.json(await service.listSlots(req.params.id, req.query)));

const responder = express.Router();
responder.use(requireAuth, requireRole('RESPONDER', 'ADMIN'));
responder.param('id', recordId);
responder.get('/', async (req, res) => res.json(await service.searchAll(req.query)));
responder.get('/statistics', async (req, res) => res.json(await service.statistics(req.query)));
responder.get('/modifications', async (req, res) => res.json(await service.listPendingModifications(req.query)));
responder.post('/modifications/:id/review', async (req, res) =>
  res.json(await service.reviewModification(req.params.id, req.body)));
responder.post('/verify-qr', async (req, res) => res.json(await service.verifyPass(req.body?.token, req.query.staffHospitalId)));
responder.post('/hospitals/blocked-slots', async (req, res) => res.status(201).json(await service.blockSlot(req.body)));
responder.delete('/hospitals/blocked-slots/:id', async (req, res) => {
  await service.unblockSlot(req.params.id);
  res.status(204).end();
});
responder.get('/hospitals/:id/blocked-slots', async (req, res) => res.json(await service.listBlockedSlots(req.params.id)));
responder.put('/hospitals/:id/schedule', async (req, res) => res.json(await service.updateSchedule(req.params.id, req.body)));
responder.post('/:id/decision', async (req, res) => res.json(await service.decide(req.params.id, req.body)));
responder.post('/:id/check-in', async (req, res) =>
  res.json(await service.checkIn(req.user.id, req.params.id, req.query.staffHospitalId)));

module.exports = { patient, hospitals, responder };
