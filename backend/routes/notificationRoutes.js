const express = require('express');
const notifications = require('../services/notificationService');
const { requireAuth } = require('../middlewares/authMiddleware');
const recordId = require('../middlewares/recordId');
const { readPage } = require('../utils/pagination');

const router = express.Router();
router.use(requireAuth);
router.param('id', recordId);
router.get('/', async (req, res) => res.json(await notifications.list(req.user.id, readPage(req.query))));
router.get('/unread-count', async (req, res) => res.json({ unreadCount: await notifications.unreadCount(req.user.id) }));
router.post('/read-all', async (req, res) => {
  await notifications.markAllRead(req.user.id);
  res.status(204).end();
});
router.post('/:id/read', async (req, res) => res.json(await notifications.markRead(req.user.id, req.params.id)));

module.exports = router;
