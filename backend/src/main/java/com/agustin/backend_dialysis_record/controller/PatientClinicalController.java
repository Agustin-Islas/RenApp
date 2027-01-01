package com.agustin.backend_dialysis_record.controller;

import com.agustin.backend_dialysis_record.dto.BatchClinicalEntriesRequest;
import com.agustin.backend_dialysis_record.dto.PatientClinicalSummaryDto;
import com.agustin.backend_dialysis_record.dto.PatientDto;
import com.agustin.backend_dialysis_record.dto.UpdateBagBrandRequest;
import com.agustin.backend_dialysis_record.service.PatientClinicalService;
import com.agustin.backend_dialysis_record.service.PatientService;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.UUID;

@Validated
@RestController
@RequestMapping("/api/patients/{patientId}")
public class PatientClinicalController {

    private final PatientClinicalService patientClinicalService;
    private final PatientService patientService;

    @Autowired
    public PatientClinicalController(
            PatientClinicalService patientClinicalService,
            PatientService patientService
    ) {
        this.patientClinicalService = patientClinicalService;
        this.patientService = patientService;
    }

    @PreAuthorize("@authz.canAccessPatient(#patientId)")
    @GetMapping("/clinical-entries")
    public ResponseEntity<PatientClinicalSummaryDto> getClinicalSummary(
            @PathVariable UUID patientId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate asOfDate
    ) {
        return ResponseEntity.ok(patientClinicalService.getClinicalSummary(patientId, asOfDate));
    }

    @PreAuthorize("@authz.isDoctorOrAdmin() and @authz.canAccessPatient(#patientId)")
    @PostMapping("/clinical-entries/batch")
    public ResponseEntity<PatientClinicalSummaryDto> addClinicalEntries(
            @PathVariable UUID patientId,
            @Valid @RequestBody BatchClinicalEntriesRequest request,
            Authentication auth
    ) {
        UUID authId = UUID.fromString(auth.getName());
        return ResponseEntity.ok(patientClinicalService.addClinicalEntries(patientId, request, authId));
    }

    @PreAuthorize("@authz.isDoctorOrAdmin() and @authz.canAccessPatient(#patientId)")
    @DeleteMapping("/clinical-entries/{entryId}")
    public ResponseEntity<Void> deleteClinicalEntry(
            @PathVariable UUID patientId,
            @PathVariable UUID entryId
    ) {
        patientClinicalService.deleteClinicalEntry(patientId, entryId);
        return ResponseEntity.noContent().build();
    }

    @PreAuthorize("@authz.canAccessPatient(#patientId)")
    @PatchMapping("/bag-brand")
    public ResponseEntity<PatientDto> updateBagBrand(
            @PathVariable UUID patientId,
            @Valid @RequestBody UpdateBagBrandRequest request
    ) {
        return ResponseEntity.ok(patientService.updateBagBrand(patientId, request.getBagBrand()));
    }
}
