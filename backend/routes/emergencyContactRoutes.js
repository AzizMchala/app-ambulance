const express = require('express');
const router = express.Router();
const emergencyContactController = require('../controllers/emergencyContactController');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

router.use(requireAuth, requireRole('PATIENT'));

router.get('/', emergencyContactController.listContacts);
router.post('/', emergencyContactController.createContact);
router.put('/:id', emergencyContactController.updateContact);
router.delete('/:id', emergencyContactController.deleteContact);

module.exports = router;
