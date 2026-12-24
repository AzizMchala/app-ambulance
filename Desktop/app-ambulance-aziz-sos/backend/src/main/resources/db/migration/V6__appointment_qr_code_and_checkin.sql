-- Module E4 : Génération de Pass QR de confirmation et validation d'arrivée (Check-in à l'accueil).

ALTER TABLE appointments
    ADD COLUMN qr_token VARCHAR(64) NULL UNIQUE,
    ADD COLUMN qr_token_created_at DATETIME(6) NULL,
    ADD COLUMN checked_in BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN checked_in_at DATETIME(6) NULL,
    ADD COLUMN checked_in_by_user_id BIGINT NULL;

ALTER TABLE appointments
    ADD CONSTRAINT fk_appointments_checked_in_user FOREIGN KEY (checked_in_by_user_id) REFERENCES users (id) ON DELETE SET NULL;

CREATE INDEX ix_appointments_qr_token ON appointments (qr_token);
