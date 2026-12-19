-- E3 / D2 : un seul hôpital. MySQL et MariaDB utilisent deux syntaxes pour DROP CHECK.
SET @drop_role = IF(VERSION() LIKE '%MariaDB%', 'ALTER TABLE users DROP CONSTRAINT ck_users_role', 'ALTER TABLE users DROP CHECK ck_users_role');
PREPARE role_change FROM @drop_role;
EXECUTE role_change;
DEALLOCATE PREPARE role_change;
ALTER TABLE users ADD CONSTRAINT ck_users_role CHECK(role IN ('PATIENT','RESPONDER','PARAMEDIC'));
CREATE TABLE hospitals (
    id         BIGINT       NOT NULL AUTO_INCREMENT,
    name       VARCHAR(150) NOT NULL,
    address    VARCHAR(255) NOT NULL,
    city       VARCHAR(80)  NOT NULL,
    phone      VARCHAR(30)  NULL,
    latitude   DOUBLE       NULL,
    longitude  DOUBLE       NULL,
    is_active  BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at DATETIME(6)  NOT NULL,
    CONSTRAINT pk_hospitals PRIMARY KEY (id),
    CONSTRAINT uq_hospitals_name_city UNIQUE (name, city),
    CONSTRAINT ck_hospitals_lat CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
    CONSTRAINT ck_hospitals_lng CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
    CONSTRAINT ck_hospitals_coords CHECK ((latitude IS NULL) = (longitude IS NULL))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
INSERT INTO hospitals(id,name,address,city,created_at) VALUES(1,'Hôpital X','Tunis','Tunis',UTC_TIMESTAMP(6));
CREATE TABLE fleet_admins(user_id BIGINT PRIMARY KEY, FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE) ENGINE=InnoDB;
CREATE TABLE ambulances (
    id               BIGINT      NOT NULL AUTO_INCREMENT,
    hospital_id      BIGINT      NOT NULL,
    plate_number     VARCHAR(20) NOT NULL,
    label            VARCHAR(60) NULL,
    vehicle_type     VARCHAR(20) NOT NULL,
    status           VARCHAR(20) NOT NULL DEFAULT 'AVAILABLE',
    last_latitude    DOUBLE      NULL,
    last_longitude   DOUBLE      NULL,
    last_position_at DATETIME(6) NULL,
    created_at       DATETIME(6) NOT NULL,
    updated_at       DATETIME(6) NOT NULL,
    version          BIGINT      NOT NULL DEFAULT 0,
    CONSTRAINT pk_ambulances PRIMARY KEY (id),
    CONSTRAINT fk_ambulances_hospital FOREIGN KEY (hospital_id) REFERENCES hospitals (id),
    CONSTRAINT uq_ambulances_plate UNIQUE (plate_number),
    CONSTRAINT ck_ambulances_type CHECK (vehicle_type IN ('BASIC', 'MEDICALIZED', 'INTENSIVE_CARE')),
    CONSTRAINT ck_ambulances_status CHECK (status IN ('AVAILABLE', 'ASSIGNED', 'OUT_OF_SERVICE')),
    CONSTRAINT ck_ambulances_lat CHECK (last_latitude IS NULL OR last_latitude BETWEEN -90 AND 90),
    CONSTRAINT ck_ambulances_lng CHECK (last_longitude IS NULL OR last_longitude BETWEEN -180 AND 180),
    CONSTRAINT ck_ambulances_coords CHECK ((last_latitude IS NULL) = (last_longitude IS NULL))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
CREATE INDEX ix_ambulances_hospital_status ON ambulances (hospital_id, status);
-- Mission = attribution d'une ambulance à un SOS accepté (créée par E3, suivie par E6).
-- Statut : ASSIGNED → EN_ROUTE → ON_SITE → TRANSPORTING → ARRIVED → COMPLETED (ou CANCELLED).
-- Règles : au plus UNE mission active par SOS et par ambulance (colonne générée + index uniques).
CREATE TABLE ambulance_missions (
    id                      BIGINT      NOT NULL AUTO_INCREMENT,
    sos_request_id          BIGINT      NOT NULL,
    ambulance_id            BIGINT      NOT NULL,
    assigned_by_user_id     BIGINT      NULL,
    destination_hospital_id BIGINT      NULL,
    status                  VARCHAR(20) NOT NULL DEFAULT 'ASSIGNED',
    assigned_at             DATETIME(6) NOT NULL,
    completed_at            DATETIME(6) NULL,
    updated_at              DATETIME(6) NOT NULL,
    version                 BIGINT      NOT NULL DEFAULT 0,
    -- 1 tant que la mission est active, NULL ensuite (MySQL accepte plusieurs NULL dans un index unique).
    active_flag TINYINT AS (IF(status IN ('COMPLETED', 'CANCELLED'), NULL, 1)) STORED,
    CONSTRAINT pk_ambulance_missions PRIMARY KEY (id),
    CONSTRAINT fk_missions_sos FOREIGN KEY (sos_request_id) REFERENCES sos_requests (id) ON DELETE CASCADE,
    CONSTRAINT fk_missions_ambulance FOREIGN KEY (ambulance_id) REFERENCES ambulances (id),
    CONSTRAINT fk_missions_assigned_by FOREIGN KEY (assigned_by_user_id) REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT fk_missions_destination FOREIGN KEY (destination_hospital_id) REFERENCES hospitals (id),
    CONSTRAINT ck_missions_status CHECK (status IN ('ASSIGNED', 'EN_ROUTE', 'ON_SITE', 'TRANSPORTING', 'ARRIVED', 'COMPLETED', 'CANCELLED')),
    CONSTRAINT uq_missions_active_sos UNIQUE (sos_request_id, active_flag),
    CONSTRAINT uq_missions_active_ambulance UNIQUE (ambulance_id, active_flag)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
CREATE INDEX ix_missions_sos ON ambulance_missions (sos_request_id);
CREATE INDEX ix_missions_ambulance_status ON ambulance_missions (ambulance_id, status);
-- -------------------------------------------------------------------------------------

CREATE TABLE paramedic_profiles (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    hospital_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL UNIQUE,
    professional_id VARCHAR(60) NOT NULL UNIQUE,
    qualification VARCHAR(120),
    approved BOOLEAN NOT NULL DEFAULT FALSE,
    rejection_reason VARCHAR(255),
    archived BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version BIGINT NOT NULL DEFAULT 0,
    FOREIGN KEY (hospital_id) REFERENCES hospitals(id),
    FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE ambulances
    MODIFY label VARCHAR(60) NOT NULL,
    ADD COLUMN paramedic_user_id BIGINT UNIQUE,
    ADD COLUMN archived BOOLEAN NOT NULL DEFAULT FALSE,
    ADD FOREIGN KEY (paramedic_user_id) REFERENCES paramedic_profiles(user_id);

CREATE TABLE ambulance_equipment (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    hospital_id BIGINT NOT NULL,
    ambulance_id BIGINT NOT NULL,
    name VARCHAR(100) NOT NULL,
    quantity INT NOT NULL CHECK (quantity BETWEEN 1 AND 999),
    operational BOOLEAN NOT NULL,
    checked_at DATETIME(6),
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version BIGINT NOT NULL DEFAULT 0,
    FOREIGN KEY (hospital_id) REFERENCES hospitals(id),
    FOREIGN KEY (ambulance_id) REFERENCES ambulances(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE availability_slots (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    hospital_id BIGINT NOT NULL,
    ambulance_id BIGINT NOT NULL,
    start_at DATETIME(6) NOT NULL,
    end_at DATETIME(6) NOT NULL,
    note VARCHAR(255),
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version BIGINT NOT NULL DEFAULT 0,
    FOREIGN KEY (hospital_id) REFERENCES hospitals(id),
    FOREIGN KEY (ambulance_id) REFERENCES ambulances(id),
    CHECK (start_at < end_at),
    INDEX ix_vehicle_interval (ambulance_id,start_at,end_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
