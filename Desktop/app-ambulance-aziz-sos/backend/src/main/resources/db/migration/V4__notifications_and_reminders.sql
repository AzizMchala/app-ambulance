-- Module E4 : Centre de notifications et rappel de rendez-vous (24h et 1h avant).

CREATE TABLE notifications (
    id             BIGINT       NOT NULL AUTO_INCREMENT,
    user_id        BIGINT       NOT NULL,
    appointment_id BIGINT       NULL,
    title          VARCHAR(150) NOT NULL,
    message        VARCHAR(500) NOT NULL,
    type           VARCHAR(30)  NOT NULL,
    is_read        BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT pk_notifications PRIMARY KEY (id),
    CONSTRAINT fk_notifications_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_notifications_appointment FOREIGN KEY (appointment_id) REFERENCES appointments (id) ON DELETE SET NULL,
    CONSTRAINT ck_notifications_type CHECK (type IN ('ACCEPTED', 'REJECTED', 'REMINDER_24H', 'REMINDER_1H', 'MODIFICATION_APPROVED', 'MODIFICATION_REJECTED'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_notifications_user_read ON notifications (user_id, is_read, created_at DESC);

CREATE TABLE scheduled_reminders (
    id             BIGINT       NOT NULL AUTO_INCREMENT,
    appointment_id BIGINT       NOT NULL,
    reminder_type  VARCHAR(20)  NOT NULL,
    scheduled_time DATETIME(6)  NOT NULL,
    status         VARCHAR(20)  NOT NULL DEFAULT 'PENDING',
    created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    sent_at        DATETIME(6)  NULL,
    CONSTRAINT pk_scheduled_reminders PRIMARY KEY (id),
    CONSTRAINT fk_reminders_appointment FOREIGN KEY (appointment_id) REFERENCES appointments (id) ON DELETE CASCADE,
    CONSTRAINT ck_reminders_type CHECK (reminder_type IN ('REMINDER_24H', 'REMINDER_1H')),
    CONSTRAINT ck_reminders_status CHECK (status IN ('PENDING', 'SENT', 'CANCELLED'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_scheduled_reminders_due ON scheduled_reminders (status, scheduled_time);
