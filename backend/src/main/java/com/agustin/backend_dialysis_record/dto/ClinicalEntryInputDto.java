package com.agustin.backend_dialysis_record.dto;

import com.agustin.backend_dialysis_record.model.ClinicalMetricType;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PastOrPresent;
import jakarta.validation.constraints.Size;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;

@Getter
@Setter
public class ClinicalEntryInputDto {
    @NotNull(message = "metricType is required")
    private ClinicalMetricType metricType;

    @NotNull(message = "recordedDate is required")
    @PastOrPresent(message = "recordedDate cannot be in the future")
    private LocalDate recordedDate;

    private Double primaryValue;
    private Double secondaryValue;

    @Size(max = 60, message = "categoryValue max length is 60")
    private String categoryValue;

    @Size(max = 300, message = "textValue max length is 300")
    private String textValue;
}
