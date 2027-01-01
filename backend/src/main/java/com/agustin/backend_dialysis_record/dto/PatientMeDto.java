package com.agustin.backend_dialysis_record.dto;

import com.agustin.backend_dialysis_record.model.auth.UserRole;
import lombok.Getter;
import lombok.Setter;

import java.util.ArrayList;
import java.util.List;

@Getter
@Setter
public class PatientMeDto extends PatientDto {
    private String email;
    private UserRole role;
    private String doctorName;
    private List<LinkedDoctorDto> linkedDoctors = new ArrayList<>();
}
