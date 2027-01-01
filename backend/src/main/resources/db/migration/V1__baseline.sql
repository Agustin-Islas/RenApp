-- Baseline schema matching the existing production PostgreSQL database (Supabase).
-- Existing databases use spring.flyway.baseline-on-migrate=true (baseline version 1).
-- Keep legacy columns (patient.doctor_id, user_account.password_hash) and nullable
-- user_account.auth_id unchanged here so existing data stays intact.

CREATE TABLE clinics (
    id UUID NOT NULL PRIMARY KEY,
    active BOOLEAN NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE,
    name VARCHAR(255) NOT NULL
);

CREATE TABLE doctor (
    id UUID NOT NULL PRIMARY KEY,
    active BOOLEAN NOT NULL,
    name VARCHAR(255),
    surname VARCHAR(255),
    clinic_id UUID
);

CREATE TABLE patient (
    id UUID NOT NULL PRIMARY KEY,
    active BOOLEAN NOT NULL,
    address VARCHAR(255),
    date_of_birth DATE,
    dni INTEGER NOT NULL,
    name VARCHAR(255),
    number BIGINT,
    surname VARCHAR(255),
    doctor_id UUID,
    clinic_id UUID,
    CONSTRAINT fk_patient_legacy_doctor FOREIGN KEY (doctor_id) REFERENCES doctor (id)
);

CREATE TABLE user_account (
    id UUID NOT NULL PRIMARY KEY,
    email VARCHAR(255) NOT NULL,
    enabled BOOLEAN NOT NULL,
    password_hash VARCHAR(255),
    role VARCHAR(255) NOT NULL,
    doctor_id UUID UNIQUE,
    patient_id UUID UNIQUE,
    auth_id UUID,
    CONSTRAINT uk_user_account_email UNIQUE (email),
    CONSTRAINT fk_user_account_doctor FOREIGN KEY (doctor_id) REFERENCES doctor (id),
    CONSTRAINT fk_user_account_patient FOREIGN KEY (patient_id) REFERENCES patient (id),
    CONSTRAINT user_account_role_check CHECK (role IN ('DOCTOR', 'PATIENT', 'ADMIN'))
);

CREATE TABLE session (
    id UUID NOT NULL PRIMARY KEY,
    active BOOLEAN NOT NULL,
    bag INTEGER NOT NULL,
    concentration REAL NOT NULL,
    date DATE,
    drainage INTEGER NOT NULL,
    "hour" TIME,
    infusion INTEGER NOT NULL,
    observations VARCHAR(255),
    partial INTEGER NOT NULL,
    patient_id UUID NOT NULL,
    clinical_date DATE,
    severity_level INTEGER,
    CONSTRAINT fk_session_patient FOREIGN KEY (patient_id) REFERENCES patient (id)
);

CREATE TABLE patient_custom_concentration (
    patient_id UUID NOT NULL,
    concentration REAL NOT NULL,
    CONSTRAINT fk_patient_custom_concentration_patient FOREIGN KEY (patient_id) REFERENCES patient (id)
);

CREATE TABLE doctor_patient_access (
    id UUID NOT NULL PRIMARY KEY,
    granted_at TIMESTAMP NOT NULL,
    doctor_id UUID NOT NULL,
    patient_id UUID NOT NULL,
    CONSTRAINT fk_dpa_doctor FOREIGN KEY (doctor_id) REFERENCES doctor (id),
    CONSTRAINT fk_dpa_patient FOREIGN KEY (patient_id) REFERENCES patient (id)
);

CREATE TABLE patient_invitation (
    id UUID NOT NULL PRIMARY KEY,
    created_at TIMESTAMP NOT NULL,
    expires_at TIMESTAMP,
    patient_dni INTEGER,
    patient_email VARCHAR(255),
    status VARCHAR(255) NOT NULL,
    doctor_id UUID NOT NULL,
    patient_id UUID,
    CONSTRAINT fk_patient_invitation_doctor FOREIGN KEY (doctor_id) REFERENCES doctor (id),
    CONSTRAINT fk_patient_invitation_patient FOREIGN KEY (patient_id) REFERENCES patient (id),
    CONSTRAINT patient_invitation_status_check CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED', 'REVOKED', 'EXPIRED'))
);

CREATE TABLE link_audit (
    id UUID NOT NULL PRIMARY KEY,
    action VARCHAR(255) NOT NULL,
    actor_id UUID NOT NULL,
    timestamp TIMESTAMP NOT NULL,
    invitation_id UUID,
    CONSTRAINT fk_link_audit_invitation FOREIGN KEY (invitation_id) REFERENCES patient_invitation (id),
    CONSTRAINT link_audit_action_check CHECK (action IN ('INVITATION_CREATED', 'INVITATION_ACCEPTED', 'INVITATION_REJECTED', 'ACCESS_REVOKED'))
);
