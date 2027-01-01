package com.agustin.backend_dialysis_record.dto;

import com.agustin.backend_dialysis_record.model.BagBrand;
import jakarta.validation.Valid;
import lombok.Getter;
import lombok.Setter;

import java.util.ArrayList;
import java.util.List;

@Getter
@Setter
public class BatchClinicalEntriesRequest {
    private BagBrand bagBrand;

    @Valid
    private List<ClinicalEntryInputDto> entries = new ArrayList<>();
}
