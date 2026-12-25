const express = require('express');
const crew = require('../services/crewService');
const reports = require('../services/reportService');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');
const recordId = require('../middlewares/recordId');

function staffRouter() {
  const router = express.Router();
  router.use(requireAuth, requireRole('RESPONDER', 'PARAMEDIC', 'ADMIN'));
  router.param('id', recordId);
  return router;
}

const members = staffRouter();
members.get('/', async (req, res) => res.json(await crew.list()));
members.get('/unassigned', async (req, res) => res.json(await crew.listUnassigned()));
members.get('/ambulances', async (req, res) => res.json(await crew.listAmbulances(req.user)));
members.post('/', async (req, res) => res.status(201).json(await crew.save(req.user, null, req.body)));
members.get('/:id', async (req, res) => res.json(await crew.get(req.params.id)));
members.put('/:id', async (req, res) => res.json(await crew.save(req.user, req.params.id, req.body)));
members.delete('/:id', async (req, res) => {
  await crew.remove(req.user, req.params.id);
  res.status(204).end();
});

// Complète /api/ambulances (E3) : l'équipage d'une ambulance du parc.
const ambulanceCrew = staffRouter();
ambulanceCrew.param('memberId', recordId);
ambulanceCrew.get('/:id/crew', async (req, res) => res.json(await crew.getCrew(req.user, req.params.id)));
ambulanceCrew.post('/:id/crew', async (req, res) => res.json(await crew.assignCrew(req.user, req.params.id, req.body)));
ambulanceCrew.delete('/:id/crew/:memberId', async (req, res) => {
  await crew.removeFromAmbulance(req.user, req.params.id, req.params.memberId);
  res.status(204).end();
});

const report = staffRouter();
report.get('/', async (req, res) => res.json(await reports.list(req.user, req.query.status)));
report.get('/pending-missions', async (req, res) => res.json(await reports.missionsToReport(req.user)));
report.get('/mission/:key', async (req, res) => res.json(await reports.getByMission(req.user, req.params.key)));
report.post('/', async (req, res) => res.status(201).json(await reports.create(req.user, req.body)));
report.get('/:id', async (req, res) => res.json(await reports.get(req.user, req.params.id)));
report.put('/:id', async (req, res) => res.json(await reports.update(req.user, req.params.id, req.body)));
report.post('/:id/submit', async (req, res) => res.json(await reports.submit(req.user, req.params.id)));
report.delete('/:id', async (req, res) => {
  await reports.remove(req.user, req.params.id);
  res.status(204).end();
});

module.exports = { members, ambulanceCrew, reports: report };
