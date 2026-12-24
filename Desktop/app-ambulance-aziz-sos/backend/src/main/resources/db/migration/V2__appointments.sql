-- Module E4 : Tables et données pour la gestion des rendez-vous hospitaliers.
-- Schéma MySQL compatibles InnoDB + UTF8MB4.

CREATE TABLE hospitals (
    id             BIGINT       NOT NULL AUTO_INCREMENT,
    name           VARCHAR(150) NOT NULL,
    address        VARCHAR(255) NOT NULL,
    city           VARCHAR(100) NOT NULL,
    phone          VARCHAR(30)  NOT NULL,
    department     VARCHAR(100) NOT NULL,
    available_days VARCHAR(50)  NOT NULL DEFAULT '1,2,3,4,5',
    created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT pk_hospitals PRIMARY KEY (id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE appointments (
    id               BIGINT       NOT NULL AUTO_INCREMENT,
    patient_id       BIGINT       NOT NULL,
    hospital_id      BIGINT       NOT NULL,
    hospital_name    VARCHAR(150) NOT NULL,
    department       VARCHAR(100) NOT NULL,
    appointment_date DATE         NOT NULL,
    time_slot        VARCHAR(30)  NOT NULL,
    reason           VARCHAR(500) NOT NULL,
    additional_info  TEXT         NULL,
    status           VARCHAR(20)  NOT NULL DEFAULT 'PENDING',
    decision_message VARCHAR(500) NULL,
    created_at       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
    version          BIGINT       NOT NULL DEFAULT 0,
    CONSTRAINT pk_appointments PRIMARY KEY (id),
    CONSTRAINT fk_appointments_patient FOREIGN KEY (patient_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_appointments_hospital FOREIGN KEY (hospital_id) REFERENCES hospitals (id) ON DELETE RESTRICT,
    CONSTRAINT ck_appointment_status CHECK (status IN ('PENDING', 'CONFIRMED', 'REJECTED', 'CANCELLED', 'COMPLETED'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE INDEX ix_appointments_patient ON appointments (patient_id, created_at DESC);
CREATE INDEX ix_appointments_hospital_date ON appointments (hospital_id, appointment_date);

-- Hôpitaux initiaux de démonstration
INSERT INTO hospitals (id, name, address, city, phone, department, available_days) VALUES
(1, 'Hôpital Habib Bourguiba', 'Avenue Habib Bourguiba', 'Tunis', '+216 71 123 456', 'Cardiologie', '1,2,3,4,5'),
(2, 'Hôpital Charles Nicolle', 'Boulevard 9 Avril 1938', 'Tunis', '+216 71 987 654', 'Médecine Générale', '1,2,3,4,5,6'),
(3, 'Hôpital Mami Aryana', 'Route de la Soukra', 'Ariana', '+216 71 555 333', 'Pneumologie', '1,2,3,4,5'),
(4, 'Hôpital d\'Enfants Béchir Hamza', 'Place Bab Saadoun', 'Tunis', '+216 71 222 111', 'Pédiatrie', '1,2,3,4,5');
