const express = require('express');
const fleet = require('../services/fleetService');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

// Module E3 — strictement interdit aux PATIENT. La gestion du parc passe par /api/fleet.
const router = express.Router();
router.use(requireAuth, requireRole('RESPONDER', 'PARAMEDIC', 'ADMIN'));

router.get('/', async (req, res) => {
  const { vehicles } = await fleet.snapshot(req.user);
  res.json({ module: 'E3', name: 'Gestion des ambulances', status: 'READY', items: vehicles });
});

module.exports = router;
