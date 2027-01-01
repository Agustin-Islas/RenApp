package com.agustin.backend_dialysis_record.dto;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.util.UUID;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class LinkedDoctorDto {
    private UUID id;
    private String name;
    private String surname;
}
