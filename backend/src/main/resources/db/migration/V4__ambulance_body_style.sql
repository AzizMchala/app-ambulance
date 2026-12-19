-- La carrosserie est indépendante du niveau de médicalisation.
ALTER TABLE ambulances
    ADD COLUMN body_style VARCHAR(12) NOT NULL DEFAULT 'VAN',
    ADD CONSTRAINT ck_ambulances_body_style CHECK (body_style IN ('VAN','SEDAN','SUV','PICKUP'));
