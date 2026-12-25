const express = require('express');
const fleet = require('../services/fleetService');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

const router = express.Router();
router.use(requireAuth, requireRole('RESPONDER', 'PARAMEDIC', 'ADMIN'));

router.get('/', async (req, res) => res.json(await fleet.snapshot(req.user)));
router.get('/history/:key', async (req, res) => res.json(await fleet.history(req.user, req.params.key)));
router.post('/logbook', async (req, res) => res.json({ id: await fleet.recordEntry(req.user, req.body ?? {}) }));
router.post('/:action', async (req, res) => res.json({ id: await fleet.execute(req.user, req.params.action, req.body) }));

module.exports = router;
