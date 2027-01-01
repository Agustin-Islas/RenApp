-- Phase 1 (Iteration 1):
-- 1) Immutable server audit timestamps on session (nullable for legacy rows).
-- 2) Bag brand profile on patient (NEFRA / BAXTER).
-- 3) Append-only patient clinical entry history for retrospective baseline tracking.

ALTER TABLE session
    ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE;

ALTER TABLE session
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE;

CREATE INDEX IF NOT EXISTS idx_session_patient_created_at
    ON session (patient_id, created_at);

ALTER TABLE patient
    ADD COLUMN IF NOT EXISTS bag_brand VARCHAR(20) NOT NULL DEFAULT 'NEFRA';

CREATE TABLE IF NOT EXISTS patient_clinical_entry (
    id UUID NOT NULL PRIMARY KEY,
    patient_id UUID NOT NULL,
    metric_type VARCHAR(40) NOT NULL,
    recorded_date DATE NOT NULL,
    primary_value DOUBLE PRECISION,
    secondary_value DOUBLE PRECISION,
    category_value VARCHAR(60),
    text_value VARCHAR(300),
    recorded_by_doctor_id UUID,
    recorded_by_name VARCHAR(120),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_clinical_entry_patient FOREIGN KEY (patient_id) REFERENCES patient (id),
    CONSTRAINT fk_clinical_entry_doctor FOREIGN KEY (recorded_by_doctor_id) REFERENCES doctor (id),
    CONSTRAINT chk_clinical_entry_metric CHECK (
        metric_type IN (
            'DRY_WEIGHT',
            'BLOOD_PRESSURE',
            'PIA',
            'KTV',
            'PET',
            'CATHETER_PLACEMENT',
            'EXTENSOR_CHANGE',
            'TUNNELITIS',
            'PERITONITIS',
            'TARGET_DAILY_UF'
        )
    )
);

CREATE INDEX IF NOT EXISTS idx_clinical_entry_patient_type_date
    ON patient_clinical_entry (patient_id, metric_type, recorded_date DESC, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_clinical_entry_doctor_id
    ON patient_clinical_entry (recorded_by_doctor_id);
