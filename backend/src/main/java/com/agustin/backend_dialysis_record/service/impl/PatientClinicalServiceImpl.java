package com.agustin.backend_dialysis_record.service.impl;

import com.agustin.backend_dialysis_record.dto.BatchClinicalEntriesRequest;
import com.agustin.backend_dialysis_record.dto.ClinicalEntryInputDto;
import com.agustin.backend_dialysis_record.dto.ClinicalPreviewDto;
import com.agustin.backend_dialysis_record.dto.PatientClinicalEntryDto;
import com.agustin.backend_dialysis_record.dto.PatientClinicalSummaryDto;
import com.agustin.backend_dialysis_record.model.BagBrand;
import com.agustin.backend_dialysis_record.model.ClinicalMetricType;
import com.agustin.backend_dialysis_record.model.Patient;
import com.agustin.backend_dialysis_record.model.PatientClinicalEntry;
import com.agustin.backend_dialysis_record.model.PetTransportType;
import com.agustin.backend_dialysis_record.model.auth.UserAccount;
import com.agustin.backend_dialysis_record.repository.PatientClinicalEntryRepository;
import com.agustin.backend_dialysis_record.repository.PatientRepository;
import com.agustin.backend_dialysis_record.repository.UserAccountRepository;
import com.agustin.backend_dialysis_record.service.PatientClinicalService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.Clock;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.Period;
import java.util.Collection;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

@Service
@Transactional
public class PatientClinicalServiceImpl implements PatientClinicalService {

    private final PatientRepository patientRepository;
    private final PatientClinicalEntryRepository entryRepository;
    private final UserAccountRepository userAccountRepository;
    private final Clock clock;

    @Autowired
    public PatientClinicalServiceImpl(
            PatientRepository patientRepository,
            PatientClinicalEntryRepository entryRepository,
            UserAccountRepository userAccountRepository,
            Clock clock
    ) {
        this.patientRepository = patientRepository;
        this.entryRepository = entryRepository;
        this.userAccountRepository = userAccountRepository;
        this.clock = clock;
    }

    @Override
    @Transactional(readOnly = true)
    public PatientClinicalSummaryDto getClinicalSummary(UUID patientId, LocalDate asOfDate) {
        Patient patient = patientRepository.findById(patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Paciente no encontrado"));

        LocalDate effectiveDate = asOfDate != null ? asOfDate : LocalDate.now(clock);
        List<PatientClinicalEntry> allEntries =
                entryRepository.findByPatientIdOrderByRecordedDateDescCreatedAtDesc(patientId);

        Map<ClinicalMetricType, PatientClinicalEntryDto> snapshot = new EnumMap<>(ClinicalMetricType.class);
        for (PatientClinicalEntry entry : allEntries) {
            if (!entry.getRecordedDate().isAfter(effectiveDate) && !snapshot.containsKey(entry.getMetricType())) {
                snapshot.put(entry.getMetricType(), toDto(entry));
            }
        }

        PatientClinicalSummaryDto summary = new PatientClinicalSummaryDto();
        summary.setPatientId(patientId);
        summary.setAgeYears(computeAge(patient.getDateOfBirth(), effectiveDate));
        summary.setBagBrand(patient.getBagBrand() != null ? patient.getBagBrand() : BagBrand.NEFRA);
        summary.setAsOfDate(effectiveDate);
        summary.setSnapshot(snapshot);
        summary.setHistory(allEntries.stream().map(this::toDto).toList());
        return summary;
    }

    @Override
    public PatientClinicalSummaryDto addClinicalEntries(
            UUID patientId,
            BatchClinicalEntriesRequest request,
            UUID actorAuthId
    ) {
        Patient patient = patientRepository.findById(patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Paciente no encontrado"));

        if (request.getBagBrand() != null) {
            BagBrand targetBrand = request.getBagBrand();
            patient.setBagBrand(targetBrand);
            patient.getCustomConcentrations().removeIf(
                    c -> targetBrand.getFixedConcentrations().stream().anyMatch(f -> Math.abs(f - c) < 0.0001f)
            );
            patientRepository.save(patient);
        }

        ActorInfo actor = resolveActor(actorAuthId);
        List<PatientClinicalEntry> existingEntries =
                entryRepository.findByPatientIdOrderByRecordedDateDescCreatedAtDesc(patientId);

        Map<ClinicalMetricType, PatientClinicalEntry> latestByMetric = new EnumMap<>(ClinicalMetricType.class);
        for (PatientClinicalEntry entry : existingEntries) {
            latestByMetric.putIfAbsent(entry.getMetricType(), entry);
        }

        if (request.getEntries() != null) {
            OffsetDateTime nowUtc = OffsetDateTime.now(clock);
            for (ClinicalEntryInputDto input : request.getEntries()) {
                validateInput(input);
                String trimmedCat = trimOrNull(input.getCategoryValue());
                String trimmedText = trimOrNull(input.getTextValue());
                PatientClinicalEntry latest = latestByMetric.get(input.getMetricType());

                if (latest != null && isEquivalentEntry(latest, input, trimmedCat, trimmedText)) {
                    continue;
                }

                PatientClinicalEntry entry = new PatientClinicalEntry();
                entry.setPatient(patient);
                entry.setMetricType(input.getMetricType());
                entry.setRecordedDate(input.getRecordedDate());
                entry.setPrimaryValue(input.getPrimaryValue());
                entry.setSecondaryValue(input.getSecondaryValue());
                entry.setCategoryValue(trimmedCat);
                entry.setTextValue(trimmedText);
                entry.setRecordedByDoctorId(actor.doctorId());
                entry.setRecordedByName(actor.displayName());
                entry.setCreatedAt(nowUtc);

                PatientClinicalEntry saved = entryRepository.save(entry);
                latestByMetric.put(saved.getMetricType(), saved);
            }
        }

        return getClinicalSummary(patientId, null);
    }

    @Override
    public void deleteClinicalEntry(UUID patientId, UUID entryId) {
        PatientClinicalEntry entry = entryRepository.findById(entryId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Registro clínico no encontrado"));

        if (entry.getPatient() == null || !entry.getPatient().getId().equals(patientId)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "El registro no pertenece al paciente indicado");
        }

        entryRepository.delete(entry);
    }

    @Override
    @Transactional(readOnly = true)
    public Map<UUID, ClinicalPreviewDto> getClinicalPreviews(Collection<UUID> patientIds) {
        Map<UUID, ClinicalPreviewDto> previews = new HashMap<>();
        if (patientIds == null || patientIds.isEmpty()) {
            return previews;
        }

        List<PatientClinicalEntry> entries =
                entryRepository.findByPatientIdInOrderByRecordedDateDescCreatedAtDesc(patientIds);

        for (PatientClinicalEntry entry : entries) {
            UUID pid = entry.getPatient().getId();
            ClinicalPreviewDto dto = previews.computeIfAbsent(pid, k -> new ClinicalPreviewDto());
            switch (entry.getMetricType()) {
                case DRY_WEIGHT -> {
                    if (dto.getDryWeightKg() == null && entry.getPrimaryValue() != null) {
                        dto.setDryWeightKg(entry.getPrimaryValue());
                        dto.setDryWeightDate(entry.getRecordedDate());
                    }
                }
                case BLOOD_PRESSURE -> {
                    if (dto.getSystolicBp() == null && entry.getPrimaryValue() != null && entry.getSecondaryValue() != null) {
                        dto.setSystolicBp((int) Math.round(entry.getPrimaryValue()));
                        dto.setDiastolicBp((int) Math.round(entry.getSecondaryValue()));
                        dto.setBpDate(entry.getRecordedDate());
                    }
                }
                case TARGET_DAILY_UF -> {
                    if (dto.getTargetDailyUfMl() == null && entry.getPrimaryValue() != null) {
                        dto.setTargetDailyUfMl((int) Math.round(entry.getPrimaryValue()));
                    }
                }
                case KTV -> {
                    if (dto.getLastKtvValue() == null && entry.getPrimaryValue() != null) {
                        dto.setLastKtvValue(entry.getPrimaryValue());
                    }
                }
                case PET -> {
                    if (dto.getLastPetTransportType() == null && entry.getCategoryValue() != null) {
                        try {
                            dto.setLastPetTransportType(PetTransportType.valueOf(entry.getCategoryValue()));
                        } catch (IllegalArgumentException ignored) {
                        }
                    }
                }
                default -> {
                }
            }
        }
        return previews;
    }

    private void validateInput(ClinicalEntryInputDto input) {
        switch (input.getMetricType()) {
            case DRY_WEIGHT -> {
                if (input.getPrimaryValue() == null || input.getPrimaryValue() < 15.0 || input.getPrimaryValue() > 300.0) {
                    throw new IllegalArgumentException("El peso debe estar entre 15 y 300 kg");
                }
            }
            case BLOOD_PRESSURE -> {
                if (input.getPrimaryValue() == null || input.getSecondaryValue() == null
                        || input.getPrimaryValue() < 50 || input.getPrimaryValue() > 300
                        || input.getSecondaryValue() < 30 || input.getSecondaryValue() > 200) {
                    throw new IllegalArgumentException("Presión arterial inválida (sistólica 50-300 / diastólica 30-200)");
                }
            }
            case PIA -> {
                if (input.getPrimaryValue() == null || input.getPrimaryValue() < 0 || input.getPrimaryValue() > 50) {
                    throw new IllegalArgumentException("La PIA debe estar entre 0 y 50 cmH2O");
                }
            }
            case KTV -> {
                if (input.getPrimaryValue() == null || input.getPrimaryValue() < 0.1 || input.getPrimaryValue() > 10.0) {
                    throw new IllegalArgumentException("El Kt/V debe estar entre 0.1 y 10.0");
                }
            }
            case PET -> {
                if (input.getCategoryValue() == null) {
                    throw new IllegalArgumentException("Debe indicar el tipo de transportador PET");
                }
                try {
                    PetTransportType.valueOf(input.getCategoryValue().trim().toUpperCase());
                } catch (IllegalArgumentException ex) {
                    throw new IllegalArgumentException("Tipo de transportador PET inválido");
                }
            }
            case TARGET_DAILY_UF -> {
                if (input.getPrimaryValue() == null || input.getPrimaryValue() > 0 || input.getPrimaryValue() < -4000) {
                    throw new IllegalArgumentException("La meta de UF diaria debe expresarse en valor negativo entre -4000 y 0 ml");
                }
            }
            case PERITONITIS -> {
                if (trimOrNull(input.getCategoryValue()) == null && trimOrNull(input.getTextValue()) == null) {
                    throw new IllegalArgumentException("Indicá al menos germen o sensibilidad para registrar peritonitis");
                }
            }
            case CATHETER_PLACEMENT, EXTENSOR_CHANGE, TUNNELITIS -> {
                // La fecha es validada por @NotNull/@PastOrPresent en el DTO.
            }
        }
    }

    private boolean isEquivalentEntry(
            PatientClinicalEntry latest,
            ClinicalEntryInputDto input,
            String trimmedCat,
            String trimmedText
    ) {
        return Objects.equals(latest.getRecordedDate(), input.getRecordedDate())
                && Objects.equals(latest.getPrimaryValue(), input.getPrimaryValue())
                && Objects.equals(latest.getSecondaryValue(), input.getSecondaryValue())
                && Objects.equals(latest.getCategoryValue(), trimmedCat)
                && Objects.equals(latest.getTextValue(), trimmedText);
    }

    private Integer computeAge(LocalDate dob, LocalDate referenceDate) {
        if (dob == null || dob.isAfter(referenceDate)) return null;
        return Period.between(dob, referenceDate).getYears();
    }

    private String trimOrNull(String value) {
        if (value == null) return null;
        String t = value.trim();
        return t.isEmpty() ? null : t;
    }

    private ActorInfo resolveActor(UUID actorAuthId) {
        if (actorAuthId == null) return new ActorInfo(null, "Médico");
        UserAccount ua = userAccountRepository.findByAuthId(actorAuthId).orElse(null);
        if (ua == null) return new ActorInfo(null, "Médico");
        if (ua.getDoctor() != null) {
            String fullName = ((ua.getDoctor().getName() != null ? ua.getDoctor().getName() : "")
                    + " " + (ua.getDoctor().getSurname() != null ? ua.getDoctor().getSurname() : "")).trim();
            return new ActorInfo(ua.getDoctor().getId(), fullName.isEmpty() ? ua.getEmail() : fullName);
        }
        return new ActorInfo(null, ua.getEmail());
    }

    private PatientClinicalEntryDto toDto(PatientClinicalEntry entry) {
        PatientClinicalEntryDto dto = new PatientClinicalEntryDto();
        dto.setId(entry.getId());
        dto.setMetricType(entry.getMetricType());
        dto.setRecordedDate(entry.getRecordedDate());
        dto.setPrimaryValue(entry.getPrimaryValue());
        dto.setSecondaryValue(entry.getSecondaryValue());
        dto.setCategoryValue(entry.getCategoryValue());
        dto.setTextValue(entry.getTextValue());
        dto.setRecordedByDoctorId(entry.getRecordedByDoctorId());
        dto.setRecordedByName(entry.getRecordedByName());
        dto.setCreatedAt(entry.getCreatedAt());
        return dto;
    }

    private record ActorInfo(UUID doctorId, String displayName) {
    }
}
