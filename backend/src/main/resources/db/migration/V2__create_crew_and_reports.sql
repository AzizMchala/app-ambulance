-- V2 Schema: E6 Crew Management and Intervention Reports

CREATE TABLE IF NOT EXISTS crew_members (
    id VARCHAR(36) PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    role VARCHAR(30) NOT NULL, -- CHAUFFEUR, AMBULANCIER, INFIRMIER, MEDECIN
    phone VARCHAR(30),
    email VARCHAR(100),
    qualification VARCHAR(150),
    active TINYINT(1) NOT NULL DEFAULT 1,
    assigned_ambulance_id VARCHAR(36) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (assigned_ambulance_id) REFERENCES ambulances(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS intervention_reports (
    id VARCHAR(36) PRIMARY KEY,
    intervention_id VARCHAR(36) NOT NULL,
    sos_id VARCHAR(36),
    ambulance_id VARCHAR(36) NOT NULL,
    ambulance_registration VARCHAR(50),
    crew_members_summary TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT', -- DRAFT, SUBMITTED
    intervention_date DATETIME NOT NULL,

    -- Timestamps
    departure_time DATETIME,
    arrival_patient_time DATETIME,
    patient_pickup_time DATETIME,
    hospital_arrival_time DATETIME,
    completion_time DATETIME,

    -- Medical and Intervention Details
    brief_description TEXT,
    observations TEXT,
    actions_performed TEXT,
    patient_condition VARCHAR(100),
    outcome VARCHAR(100),
    additional_comments TEXT,

    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (ambulance_id) REFERENCES ambulances(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
