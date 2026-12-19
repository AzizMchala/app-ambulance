CREATE TABLE medical_teams (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    hospital_id BIGINT NOT NULL,
    name VARCHAR(80) NOT NULL,
    version BIGINT NOT NULL DEFAULT 0,
    UNIQUE (hospital_id, name),
    FOREIGN KEY (hospital_id) REFERENCES hospitals(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE medical_team_members (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    team_id BIGINT NOT NULL,
    name VARCHAR(120) NOT NULL,
    specialty VARCHAR(60) NOT NULL,
    UNIQUE (team_id, name),
    FOREIGN KEY (team_id) REFERENCES medical_teams(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE ambulances
    ADD COLUMN team_id BIGINT NULL UNIQUE,
    ADD CONSTRAINT fk_vehicle_team FOREIGN KEY (team_id) REFERENCES medical_teams(id);
