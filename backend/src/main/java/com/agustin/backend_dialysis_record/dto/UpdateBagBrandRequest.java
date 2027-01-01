package com.agustin.backend_dialysis_record.dto;

import com.agustin.backend_dialysis_record.model.BagBrand;
import jakarta.validation.constraints.NotNull;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
public class UpdateBagBrandRequest {
    @NotNull(message = "bagBrand is required")
    private BagBrand bagBrand;
}
