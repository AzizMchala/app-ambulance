const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const { requireAuth } = require('../middlewares/authMiddleware');

router.post('/register', authController.register);
router.post('/login', authController.login);
router.post('/google', authController.googleLogin);
router.post('/forgot-password', authController.forgotPassword);
router.post('/reset-password', authController.resetPassword);
router.post('/biometric/login', authController.biometricLogin);
router.post('/biometric/enroll', requireAuth, authController.enrollBiometric);
router.delete('/biometric/enroll', requireAuth, authController.revokeBiometric);
router.get('/me', requireAuth, authController.me);

module.exports = router;
