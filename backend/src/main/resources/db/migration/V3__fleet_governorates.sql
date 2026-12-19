-- Le secteur de rattachement est indépendant de la dernière position GPS.
CREATE TABLE governorates (
    code CHAR(5) PRIMARY KEY,
    name VARCHAR(40) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO governorates (code,name) VALUES
    ('TN-11', 'Tunis'),
    ('TN-12', 'Ariana'),
    ('TN-13', 'Ben Arous'),
    ('TN-14', 'Manouba'),
    ('TN-21', 'Nabeul'),
    ('TN-22', 'Zaghouan'),
    ('TN-23', 'Bizerte'),
    ('TN-31', 'Béja'),
    ('TN-32', 'Jendouba'),
    ('TN-33', 'Le Kef'),
    ('TN-34', 'Siliana'),
    ('TN-41', 'Kairouan'),
    ('TN-42', 'Kasserine'),
    ('TN-43', 'Sidi Bouzid'),
    ('TN-51', 'Sousse'),
    ('TN-52', 'Monastir'),
    ('TN-53', 'Mahdia'),
    ('TN-61', 'Sfax'),
    ('TN-71', 'Gafsa'),
    ('TN-72', 'Tozeur'),
    ('TN-73', 'Kébili'),
    ('TN-81', 'Gabès'),
    ('TN-82', 'Médenine'),
    ('TN-83', 'Tataouine');

ALTER TABLE ambulances
    ADD COLUMN governorate VARCHAR(40) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
    ADD CONSTRAINT fk_ambulances_governorate FOREIGN KEY (governorate) REFERENCES governorates(name),
    ADD INDEX ix_ambulance_coverage (hospital_id, archived, status, governorate);
