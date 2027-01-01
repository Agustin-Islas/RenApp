package com.agustin.backend_dialysis_record.dto;

import com.agustin.backend_dialysis_record.model.ClinicalMetricType;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.UUID;

@Getter
@Setter
public class PatientClinicalEntryDto {
    private UUID id;
    private ClinicalMetricType metricType;
    private LocalDate recordedDate;
    private Double primaryValue;
    private Double secondaryValue;
    private String categoryValue;
    private String textValue;
    private UUID recordedByDoctorId;
    private String recordedByName;
    private OffsetDateTime createdAt;
}
