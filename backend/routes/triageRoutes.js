const express = require('express');
const router = express.Router();
const triageController = require('../controllers/triageController');
const { optionalAuth } = require('../middlewares/authMiddleware');

router.get('/', optionalAuth, triageController.listTriages);
router.post('/voice', optionalAuth, triageController.analyzeVoiceEmergency);
router.get('/:id', optionalAuth, triageController.getTriageById);

module.exports = router;
