const express = require('express');
const router = express.Router();
const adminController = require('../controllers/adminController');
const { requireAuth, requireRole } = require('../middlewares/authMiddleware');

router.use(requireAuth, requireRole('ADMIN'));

router.get('/staff', adminController.listStaff);
router.post('/staff', adminController.createStaff);
router.patch('/staff/:id/status', adminController.updateStaffStatus);

module.exports = router;
