package com.agustin.backend_dialysis_record.dto;

import com.agustin.backend_dialysis_record.model.BagBrand;
import com.agustin.backend_dialysis_record.model.ClinicalMetricType;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Getter
@Setter
public class PatientClinicalSummaryDto {
    private UUID patientId;
    private Integer ageYears;
    private BagBrand bagBrand;
    private LocalDate asOfDate;
    private Map<ClinicalMetricType, PatientClinicalEntryDto> snapshot = new EnumMap<>(ClinicalMetricType.class);
    private List<PatientClinicalEntryDto> history = new ArrayList<>();
}
