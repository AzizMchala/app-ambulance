const express = require('express');
const router = express.Router();
const reminderController = require('../controllers/reminderController');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

router.use(requireAuth, requireRole('PATIENT'));

router.get('/', reminderController.listReminders);
router.post('/', reminderController.createReminder);
router.put('/:id', reminderController.updateReminder);
router.delete('/:id', reminderController.deleteReminder);
router.post('/:id/confirm-intake', reminderController.confirmIntake);
router.post('/:id/snooze', reminderController.snoozeReminder);

module.exports = router;
