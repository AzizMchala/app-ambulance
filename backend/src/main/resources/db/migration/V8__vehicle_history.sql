ALTER TABLE ambulances ADD COLUMN qr_key CHAR(36) NULL;
UPDATE ambulances SET qr_key=UUID() WHERE qr_key IS NULL;
ALTER TABLE ambulances MODIFY qr_key CHAR(36) NOT NULL DEFAULT (UUID()), ADD UNIQUE KEY uq_vehicle_qr(qr_key);

CREATE TABLE vehicle_events (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    ambulance_id BIGINT NOT NULL,
    category VARCHAR(24) NOT NULL,
    detail VARCHAR(600) NOT NULL,
    occurred_at DATETIME(6) NOT NULL,
    INDEX ix_vehicle_events (ambulance_id,occurred_at),
    FOREIGN KEY (ambulance_id) REFERENCES ambulances(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
