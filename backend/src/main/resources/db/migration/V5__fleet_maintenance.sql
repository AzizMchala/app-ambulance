-- Keep the dispatch status OUT_OF_SERVICE while a repair is open.
ALTER TABLE ambulances
    ADD COLUMN maintenance_reason VARCHAR(255) NULL,
    ADD CONSTRAINT ck_maintenance_offline CHECK
      (maintenance_reason IS NULL OR (status='OUT_OF_SERVICE' AND CHAR_LENGTH(TRIM(maintenance_reason))>0));
