-- Module E4 : Configuration des plages horaires et blocage de créneaux hospitaliers.

ALTER TABLE hospitals
    ADD COLUMN working_hours_start VARCHAR(10) NOT NULL DEFAULT '08:00',
    ADD COLUMN working_hours_end   VARCHAR(10) NOT NULL DEFAULT '17:00',
    ADD COLUMN slot_duration_minutes INT NOT NULL DEFAULT 30;

CREATE TABLE hospital_blocked_slots (
    id             BIGINT       NOT NULL AUTO_INCREMENT,
    hospital_id    BIGINT       NOT NULL,
    department     VARCHAR(100) NULL,
    blocked_date   DATE         NOT NULL,
    time_slot      VARCHAR(30)  NULL,
    reason         VARCHAR(255) NULL,
    created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT pk_hospital_blocked_slots PRIMARY KEY (id),
    CONSTRAINT fk_blocked_slots_hospital FOREIGN KEY (hospital_id) REFERENCES hospitals (id) ON DELETE CASCADE
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_blocked_slots_lookup ON hospital_blocked_slots (hospital_id, blocked_date, department);
