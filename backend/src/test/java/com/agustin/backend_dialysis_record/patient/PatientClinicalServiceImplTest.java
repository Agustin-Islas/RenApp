package com.agustin.backend_dialysis_record.patient;

import com.agustin.backend_dialysis_record.dto.BatchClinicalEntriesRequest;
import com.agustin.backend_dialysis_record.dto.ClinicalEntryInputDto;
import com.agustin.backend_dialysis_record.dto.ClinicalPreviewDto;
import com.agustin.backend_dialysis_record.dto.PatientClinicalSummaryDto;
import com.agustin.backend_dialysis_record.model.BagBrand;
import com.agustin.backend_dialysis_record.model.ClinicalMetricType;
import com.agustin.backend_dialysis_record.model.Doctor;
import com.agustin.backend_dialysis_record.model.Patient;
import com.agustin.backend_dialysis_record.model.PatientClinicalEntry;
import com.agustin.backend_dialysis_record.model.auth.UserAccount;
import com.agustin.backend_dialysis_record.model.auth.UserRole;
import com.agustin.backend_dialysis_record.repository.PatientClinicalEntryRepository;
import com.agustin.backend_dialysis_record.repository.PatientRepository;
import com.agustin.backend_dialysis_record.repository.UserAccountRepository;
import com.agustin.backend_dialysis_record.service.impl.PatientClinicalServiceImpl;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@DisplayName("PatientClinicalServiceImpl — Ficha basal retrospectiva y evolución")
class PatientClinicalServiceImplTest {

    @Mock
    private PatientRepository patientRepository;
    @Mock
    private PatientClinicalEntryRepository entryRepository;
    @Mock
    private UserAccountRepository userAccountRepository;

    private PatientClinicalServiceImpl service;
    private Clock clock;
    private UUID patientId;
    private UUID doctorAuthId;
    private Patient patient;

    @BeforeEach
    void setUp() {
        clock = Clock.fixed(Instant.parse("2026-12-20T15:00:00Z"), ZoneOffset.UTC);
        service = new PatientClinicalServiceImpl(patientRepository, entryRepository, userAccountRepository, clock);

        patientId = UUID.randomUUID();
        doctorAuthId = UUID.randomUUID();

        patient = new Patient();
        patient.setId(patientId);
        patient.setName("Carlos");
        patient.setSurname("Méndez");
        patient.setDateOfBirth(LocalDate.of(1962, 6, 1));
        patient.setBagBrand(BagBrand.NEFRA);
    }

    @Test
    @DisplayName("getClinicalSummary respeta asOfDate retrospectivo manteniendo todo el historial")
    void getClinicalSummary_respetaAsOfDateRetrospectivo() {
        PatientClinicalEntry decWeight = new PatientClinicalEntry();
        decWeight.setId(UUID.randomUUID());
        decWeight.setPatient(patient);
        decWeight.setMetricType(ClinicalMetricType.DRY_WEIGHT);
        decWeight.setRecordedDate(LocalDate.of(2026, 12, 12));
        decWeight.setPrimaryValue(68.5);
        decWeight.setCreatedAt(OffsetDateTime.now(clock));

        PatientClinicalEntry novWeight = new PatientClinicalEntry();
        novWeight.setId(UUID.randomUUID());
        novWeight.setPatient(patient);
        novWeight.setMetricType(ClinicalMetricType.DRY_WEIGHT);
        novWeight.setRecordedDate(LocalDate.of(2026, 11, 10));
        novWeight.setPrimaryValue(69.8);
        novWeight.setCreatedAt(OffsetDateTime.now(clock).minusMonths(1));

        when(patientRepository.findById(patientId)).thenReturn(Optional.of(patient));
        when(entryRepository.findByPatientIdOrderByRecordedDateDescCreatedAtDesc(patientId))
                .thenReturn(List.of(decWeight, novWeight));

        PatientClinicalSummaryDto novView = service.getClinicalSummary(patientId, LocalDate.of(2026, 11, 30));

        assertEquals(64, novView.getAgeYears());
        assertEquals(BagBrand.NEFRA, novView.getBagBrand());
        assertEquals(69.8, novView.getSnapshot().get(ClinicalMetricType.DRY_WEIGHT).getPrimaryValue());
        assertEquals(2, novView.getHistory().size());
    }

    @Test
    @DisplayName("addClinicalEntries omite duplicados idénticos y persiste cambios nuevos")
    void addClinicalEntries_deduplicaYPersisteNuevos() {
        PatientClinicalEntry existingWeight = new PatientClinicalEntry();
        existingWeight.setId(UUID.randomUUID());
        existingWeight.setPatient(patient);
        existingWeight.setMetricType(ClinicalMetricType.DRY_WEIGHT);
        existingWeight.setRecordedDate(LocalDate.of(2026, 11, 10));
        existingWeight.setPrimaryValue(69.8);

        Doctor doctor = new Doctor();
        doctor.setId(UUID.randomUUID());
        doctor.setName("Inés");
        doctor.setSurname("García");

        UserAccount ua = new UserAccount();
        ua.setId(UUID.randomUUID());
        ua.setAuthId(doctorAuthId);
        ua.setRole(UserRole.DOCTOR);
        ua.setDoctor(doctor);

        when(patientRepository.findById(patientId)).thenReturn(Optional.of(patient));
        when(userAccountRepository.findByAuthId(doctorAuthId)).thenReturn(Optional.of(ua));
        when(entryRepository.findByPatientIdOrderByRecordedDateDescCreatedAtDesc(patientId))
                .thenReturn(List.of(existingWeight));
        when(entryRepository.save(any(PatientClinicalEntry.class)))
                .thenAnswer(inv -> inv.getArgument(0));

        ClinicalEntryInputDto sameWeight = new ClinicalEntryInputDto();
        sameWeight.setMetricType(ClinicalMetricType.DRY_WEIGHT);
        sameWeight.setRecordedDate(LocalDate.of(2026, 11, 10));
        sameWeight.setPrimaryValue(69.8);

        ClinicalEntryInputDto newBp = new ClinicalEntryInputDto();
        newBp.setMetricType(ClinicalMetricType.BLOOD_PRESSURE);
        newBp.setRecordedDate(LocalDate.of(2026, 12, 15));
        newBp.setPrimaryValue(135.0);
        newBp.setSecondaryValue(82.0);

        BatchClinicalEntriesRequest req = new BatchClinicalEntriesRequest();
        req.setBagBrand(BagBrand.BAXTER);
        req.setEntries(List.of(sameWeight, newBp));

        service.addClinicalEntries(patientId, req, doctorAuthId);

        assertEquals(BagBrand.BAXTER, patient.getBagBrand());
        verify(entryRepository, times(1)).save(any(PatientClinicalEntry.class));
    }

    @Test
    @DisplayName("getClinicalPreviews consolida el último peso, PA y meta UF en lote")
    void getClinicalPreviews_consolidaEnLote() {
        PatientClinicalEntry bp = new PatientClinicalEntry();
        bp.setId(UUID.randomUUID());
        bp.setPatient(patient);
        bp.setMetricType(ClinicalMetricType.BLOOD_PRESSURE);
        bp.setRecordedDate(LocalDate.of(2026, 12, 15));
        bp.setPrimaryValue(130.0);
        bp.setSecondaryValue(80.0);

        PatientClinicalEntry targetUf = new PatientClinicalEntry();
        targetUf.setId(UUID.randomUUID());
        targetUf.setPatient(patient);
        targetUf.setMetricType(ClinicalMetricType.TARGET_DAILY_UF);
        targetUf.setRecordedDate(LocalDate.of(2026, 12, 15));
        targetUf.setPrimaryValue(-500.0);

        when(entryRepository.findByPatientIdInOrderByRecordedDateDescCreatedAtDesc(List.of(patientId)))
                .thenReturn(List.of(bp, targetUf));

        Map<UUID, ClinicalPreviewDto> previews = service.getClinicalPreviews(List.of(patientId));

        assertEquals(130, previews.get(patientId).getSystolicBp());
        assertEquals(80, previews.get(patientId).getDiastolicBp());
        assertEquals(-500, previews.get(patientId).getTargetDailyUfMl());
    }
}
