const { db, inTransaction } = require('../config/database');
const { ApiError } = require('../middlewares/errorHandler');
const { pageOf } = require('../utils/pagination');

const format = (row) => ({
  id: row.id,
  userId: row.user_id,
  appointmentId: row.appointment_id,
  title: row.title,
  message: row.message,
  type: row.type,
  isRead: row.is_read,
  createdAt: row.created_at
});

/** « lundi 28 décembre 2026 » */
const longDay = (day) =>
  new Intl.DateTimeFormat('fr-FR', { dateStyle: 'full', timeZone: 'UTC' }).format(new Date(`${day}T00:00:00Z`));

const notify = (tx, appointment, type, title, message) => tx.run`
  INSERT INTO notifications (user_id, appointment_id, type, title, message)
  VALUES (${appointment.patient_id}, ${appointment.id}, ${type}, ${title}, ${message})`;

const cancelReminders = (tx, appointmentId) => tx.run`
  UPDATE scheduled_reminders SET status = 'CANCELLED' WHERE appointment_id = ${appointmentId} AND status = 'PENDING'`;

/** Rappels 24 h et 1 h avant, à l'heure de Tunis. Un rappel déjà dépassé n'est pas créé. */
async function scheduleReminders(tx, appointmentId) {
  await cancelReminders(tx, appointmentId);
  await tx.run`
    INSERT INTO scheduled_reminders (appointment_id, reminder_type, scheduled_time)
    SELECT id, kind, due FROM (
      SELECT a.id, r.kind,
             (a.appointment_date + left(a.time_slot, 5)::time) AT TIME ZONE 'Africa/Tunis' - r.delay AS due
      FROM appointments a
      CROSS JOIN (VALUES ('REMINDER_24H', interval '24 hours'), ('REMINDER_1H', interval '1 hour')) AS r (kind, delay)
      WHERE a.id = ${appointmentId}
    ) planned WHERE due > now()`;
}

/** Transforme les rappels arrivés à échéance en notifications, si le rendez-vous est toujours confirmé. */
function processDueReminders() {
  return inTransaction(async (tx) => {
    // SKIP LOCKED : deux serveurs ne distribuent jamais le même rappel.
    const due = await tx.rows`
      SELECT r.id AS reminder_id, r.reminder_type, a.* FROM scheduled_reminders r JOIN appointments a ON a.id = r.appointment_id
      WHERE r.status = 'PENDING' AND r.scheduled_time <= now() ORDER BY r.id LIMIT 200 FOR UPDATE OF r SKIP LOCKED`;
    for (const item of due) {
      const confirmed = item.status === 'CONFIRMED';
      if (confirmed && item.reminder_type === 'REMINDER_24H') {
        await notify(tx, item, 'REMINDER_24H', 'Rendez-vous demain',
          `${item.hospital_name} (${item.department}), demain de ${item.time_slot.replace(' - ', ' à ')}.`);
      } else if (confirmed) {
        await notify(tx, item, 'REMINDER_1H', 'Rendez-vous dans une heure',
          `${item.hospital_name} (${item.department}), de ${item.time_slot.replace(' - ', ' à ')}.`);
      }
      await tx.run`UPDATE scheduled_reminders SET status = ${confirmed ? 'SENT' : 'CANCELLED'},
        sent_at = ${confirmed ? new Date() : null} WHERE id = ${item.reminder_id}`;
    }
    return due.length;
  });
}

/** Vérifie les rappels chaque minute. Renvoie la fonction d'arrêt. */
function startReminderScheduler() {
  const tick = () => processDueReminders().catch((error) => console.error('Rappels de rendez-vous :', error.message));
  const timer = setInterval(tick, 60_000);
  tick();
  return () => clearInterval(timer);
}

async function list(userId, page) {
  const { total } = await db.one`SELECT count(*) AS total FROM notifications WHERE user_id = ${userId}`;
  const items = await db.rows`SELECT * FROM notifications WHERE user_id = ${userId}
    ORDER BY created_at DESC, id DESC LIMIT ${page.size} OFFSET ${page.offset}`;
  return pageOf(items.map(format), page, total);
}

async function unreadCount(userId) {
  const { total } = await db.one`SELECT count(*) AS total FROM notifications WHERE user_id = ${userId} AND NOT is_read`;
  return total;
}

async function markRead(userId, id) {
  const row = await db.one`UPDATE notifications SET is_read = TRUE WHERE id = ${id} AND user_id = ${userId} RETURNING *`;
  if (!row) throw ApiError.notFound('NOTIFICATION_NOT_FOUND', 'Notification introuvable.');
  return format(row);
}

const markAllRead = (userId) => db.run`UPDATE notifications SET is_read = TRUE WHERE user_id = ${userId} AND NOT is_read`;

module.exports = {
  longDay, notify, scheduleReminders, cancelReminders, processDueReminders, startReminderScheduler,
  list, unreadCount, markRead, markAllRead
};
