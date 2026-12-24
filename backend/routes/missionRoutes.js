const express = require('express');
const router = express.Router();
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

// Espace réservé au Module E6 (Équipe et rapport d'ambulance) — strictement interdit aux PATIENT.
router.use(requireAuth, requireRole('RESPONDER', 'PARAMEDIC', 'ADMIN'));

router.get('/', (req, res) => {
  res.status(200).json({
    module: 'E6',
    name: "Équipe et rapport d'ambulance",
    status: 'PLACEHOLDER_READY',
    items: []
  });
});

router.post('/', (req, res) => {
  res.status(501).json({
    status: 501,
    code: 'MODULE_NOT_IMPLEMENTED',
    message: "Emplacement réservé au module E6 (Équipe et rapport d'ambulance)."
  });
});

module.exports = router;
