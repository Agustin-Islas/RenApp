package com.agustin.backend_dialysis_record.repository;

import com.agustin.backend_dialysis_record.model.PatientClinicalEntry;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface PatientClinicalEntryRepository extends JpaRepository<PatientClinicalEntry, UUID> {

    List<PatientClinicalEntry> findByPatientIdOrderByRecordedDateDescCreatedAtDesc(UUID patientId);

    List<PatientClinicalEntry> findByPatientIdAndRecordedDateLessThanEqualOrderByRecordedDateDescCreatedAtDesc(
            UUID patientId, LocalDate asOfDate);

    List<PatientClinicalEntry> findByPatientIdInOrderByRecordedDateDescCreatedAtDesc(
            Collection<UUID> patientIds);
}
