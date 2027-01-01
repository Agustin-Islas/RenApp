-- Pilot readiness: non-destructive foreign key / timeline indexes and lossless
-- alignment of session.observations length with SessionDto (@Size(max = 500)).

CREATE INDEX IF NOT EXISTS idx_doctor_patient_access_doctor_patient
    ON doctor_patient_access (doctor_id, patient_id);

CREATE INDEX IF NOT EXISTS idx_doctor_patient_access_patient_id
    ON doctor_patient_access (patient_id);

CREATE INDEX IF NOT EXISTS idx_link_audit_invitation_id
    ON link_audit (invitation_id);

CREATE INDEX IF NOT EXISTS idx_patient_doctor_id
    ON patient (doctor_id);

CREATE INDEX IF NOT EXISTS idx_patient_dni
    ON patient (dni);

CREATE INDEX IF NOT EXISTS idx_patient_custom_concentration_patient_id
    ON patient_custom_concentration (patient_id);

CREATE INDEX IF NOT EXISTS idx_patient_invitation_doctor_id
    ON patient_invitation (doctor_id);

CREATE INDEX IF NOT EXISTS idx_patient_invitation_patient_id
    ON patient_invitation (patient_id);

CREATE INDEX IF NOT EXISTS idx_patient_invitation_patient_email
    ON patient_invitation (patient_email);

CREATE INDEX IF NOT EXISTS idx_patient_invitation_patient_dni
    ON patient_invitation (patient_dni);

CREATE INDEX IF NOT EXISTS idx_user_account_auth_id
    ON user_account (auth_id);

CREATE INDEX IF NOT EXISTS idx_session_patient_clinical_timeline
    ON session (patient_id, clinical_date DESC, date DESC, "hour" DESC);

CREATE INDEX IF NOT EXISTS idx_session_patient_date_timeline
    ON session (patient_id, date DESC, "hour" DESC);

ALTER TABLE session
    ALTER COLUMN observations TYPE VARCHAR(500);
