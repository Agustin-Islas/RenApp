package com.agustin.backend_dialysis_record.dto;

import com.agustin.backend_dialysis_record.model.PetTransportType;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class ClinicalPreviewDto {
    private Double dryWeightKg;
    private LocalDate dryWeightDate;
    private Integer systolicBp;
    private Integer diastolicBp;
    private LocalDate bpDate;
    private Integer targetDailyUfMl;
    private Double lastKtvValue;
    private PetTransportType lastPetTransportType;
}
