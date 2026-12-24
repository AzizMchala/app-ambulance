-- Module E4 : Système de demandes de modification de rendez-vous avec approbation de l'hôpital.

CREATE TABLE appointment_modification_requests (
    id                 BIGINT       NOT NULL AUTO_INCREMENT,
    appointment_id     BIGINT       NOT NULL,
    patient_id         BIGINT       NOT NULL,
    hospital_id        BIGINT       NOT NULL,
    hospital_name      VARCHAR(150) NOT NULL,
    old_date           DATE         NOT NULL,
    old_time_slot      VARCHAR(30)  NOT NULL,
    old_reason         VARCHAR(500) NOT NULL,
    new_date           DATE         NOT NULL,
    new_time_slot      VARCHAR(30)  NOT NULL,
    new_reason         VARCHAR(500) NOT NULL,
    patient_message    VARCHAR(500) NULL,
    status             VARCHAR(20)  NOT NULL DEFAULT 'PENDING',
    hospital_response  VARCHAR(500) NULL,
    created_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    reviewed_at        DATETIME(6)  NULL,
    version            BIGINT       NOT NULL DEFAULT 0,
    CONSTRAINT pk_appointment_modifications PRIMARY KEY (id),
    CONSTRAINT fk_app_mod_appointment FOREIGN KEY (appointment_id) REFERENCES appointments (id) ON DELETE CASCADE,
    CONSTRAINT fk_app_mod_patient FOREIGN KEY (patient_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_app_mod_hospital FOREIGN KEY (hospital_id) REFERENCES hospitals (id) ON DELETE CASCADE,
    CONSTRAINT ck_app_mod_status CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_app_mod_patient ON appointment_modification_requests (patient_id, created_at DESC);
CREATE INDEX ix_app_mod_hospital_status ON appointment_modification_requests (hospital_id, status, created_at);
CREATE INDEX ix_app_mod_appointment_status ON appointment_modification_requests (appointment_id, status);
