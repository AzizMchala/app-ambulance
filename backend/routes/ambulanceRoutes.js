const express = require('express');
const router = express.Router();
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

// Espace réservé au Module E3 (Gestion des ambulances) — strictement interdit aux PATIENT.
router.use(requireAuth, requireRole('RESPONDER', 'PARAMEDIC', 'ADMIN'));

router.get('/', (req, res) => {
  res.status(200).json({
    module: 'E3',
    name: 'Gestion des ambulances',
    status: 'PLACEHOLDER_READY',
    items: []
  });
});

router.post('/', (req, res) => {
  res.status(501).json({
    status: 501,
    code: 'MODULE_NOT_IMPLEMENTED',
    message: 'Emplacement réservé au module E3 (Gestion des ambulances).'
  });
});

module.exports = router;
