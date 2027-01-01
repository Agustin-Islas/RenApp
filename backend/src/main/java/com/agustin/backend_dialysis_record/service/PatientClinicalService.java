package com.agustin.backend_dialysis_record.service;

import com.agustin.backend_dialysis_record.dto.BatchClinicalEntriesRequest;
import com.agustin.backend_dialysis_record.dto.ClinicalPreviewDto;
import com.agustin.backend_dialysis_record.dto.PatientClinicalSummaryDto;

import java.time.LocalDate;
import java.util.Collection;
import java.util.Map;
import java.util.UUID;

public interface PatientClinicalService {

    PatientClinicalSummaryDto getClinicalSummary(UUID patientId, LocalDate asOfDate);

    PatientClinicalSummaryDto addClinicalEntries(UUID patientId, BatchClinicalEntriesRequest request, UUID actorAuthId);

    void deleteClinicalEntry(UUID patientId, UUID entryId);

    Map<UUID, ClinicalPreviewDto> getClinicalPreviews(Collection<UUID> patientIds);
}
