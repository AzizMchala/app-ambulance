const express = require('express');
const fleet = require('../services/fleetService');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

// Module E6 — strictement interdit aux PATIENT.
const router = express.Router();
router.use(requireAuth, requireRole('RESPONDER', 'PARAMEDIC', 'ADMIN'));

router.get('/', async (req, res) => {
  res.json({ module: 'E6', name: "Équipe et rapport d'ambulance", status: 'READY', items: await fleet.missions(req.user) });
});

module.exports = router;
