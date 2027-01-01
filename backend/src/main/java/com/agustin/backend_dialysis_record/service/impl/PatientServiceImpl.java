package com.agustin.backend_dialysis_record.service.impl;

import com.agustin.backend_dialysis_record.dto.LinkedDoctorDto;
import com.agustin.backend_dialysis_record.dto.PatientDto;
import com.agustin.backend_dialysis_record.dto.PatientMeDto;
import com.agustin.backend_dialysis_record.mapper.PatientMapper;
import com.agustin.backend_dialysis_record.model.BagBrand;
import com.agustin.backend_dialysis_record.model.DoctorPatientAccess;
import com.agustin.backend_dialysis_record.model.InvitationStatus;
import com.agustin.backend_dialysis_record.model.LinkAudit;
import com.agustin.backend_dialysis_record.model.LinkAuditAction;
import com.agustin.backend_dialysis_record.model.Patient;
import com.agustin.backend_dialysis_record.model.PatientInvitation;
import com.agustin.backend_dialysis_record.model.Session;
import com.agustin.backend_dialysis_record.model.auth.UserAccount;
import com.agustin.backend_dialysis_record.repository.DoctorPatientAccessRepository;
import com.agustin.backend_dialysis_record.repository.LinkAuditRepository;
import com.agustin.backend_dialysis_record.repository.PatientInvitationRepository;
import com.agustin.backend_dialysis_record.repository.PatientRepository;
import com.agustin.backend_dialysis_record.repository.UserAccountRepository;
import com.agustin.backend_dialysis_record.service.PatientService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@Transactional
public class PatientServiceImpl implements PatientService {

    private final PatientRepository patientRepository;
    private final UserAccountRepository userAccountRepository;
    private final DoctorPatientAccessRepository doctorPatientAccessRepository;
    private final PatientInvitationRepository patientInvitationRepository;
    private final LinkAuditRepository linkAuditRepository;
    private final PatientMapper patientMapper;
    private final SessionServiceImpl sessionService;

    @Autowired
    public PatientServiceImpl(PatientRepository patientRepository, UserAccountRepository userAccountRepository, DoctorPatientAccessRepository doctorPatientAccessRepository, PatientInvitationRepository patientInvitationRepository, LinkAuditRepository linkAuditRepository, PatientMapper patientMapper, SessionServiceImpl sessionService) {
        this.patientRepository = patientRepository;
        this.userAccountRepository = userAccountRepository;
        this.doctorPatientAccessRepository = doctorPatientAccessRepository;
        this.patientInvitationRepository = patientInvitationRepository;
        this.linkAuditRepository = linkAuditRepository;
        this.patientMapper = patientMapper;
        this.sessionService = sessionService;
    }

    @Override
    @Transactional(readOnly = true)
    public List<PatientDto> findAll() {
        return patientRepository.findAll()
                .stream().map(patientMapper::toDto).toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<PatientDto> findPatientsByDoctor(UUID doctorId) {
        return doctorPatientAccessRepository.findByDoctorId(doctorId)
                .stream()
                .map(access -> patientMapper.toDto(access.getPatient()))
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public PatientDto findById(UUID id) {
        return patientRepository.findById(id).map(patientMapper::toDto)
                .orElseThrow(() -> new RuntimeException("Patient not found with id: " + id));
    }

    @Override
    public PatientDto create(PatientDto patientDto, UUID creatorDoctorId) {
        BagBrand brand = patientDto.getBagBrand() != null ? patientDto.getBagBrand() : BagBrand.NEFRA;
        validateCustomConcentrations(patientDto.getCustomConcentrations(), brand);
        Patient savePatient = patientRepository.save(patientMapper.toEntity(patientDto));
        
        if (creatorDoctorId != null) {
            com.agustin.backend_dialysis_record.model.Doctor doctor = new com.agustin.backend_dialysis_record.model.Doctor();
            doctor.setId(creatorDoctorId);
            com.agustin.backend_dialysis_record.model.DoctorPatientAccess access = new com.agustin.backend_dialysis_record.model.DoctorPatientAccess();
            access.setDoctor(doctor);
            access.setPatient(savePatient);
            doctorPatientAccessRepository.save(access);
        }
        
        return patientMapper.toDto(savePatient);
    }

    @Override
    public PatientDto update(UUID id, PatientDto patientDto) {
        if (patientDto.getId() != null && !patientDto.getId().equals(id))
            throw new IllegalArgumentException("Path id and DTO id must match");

        Patient patient = patientRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Patient not found with id: " + id));
        BagBrand effectiveBrand = patientDto.getBagBrand() != null
                ? patientDto.getBagBrand()
                : (patient.getBagBrand() != null ? patient.getBagBrand() : BagBrand.NEFRA);
        validateCustomConcentrations(patientDto.getCustomConcentrations(), effectiveBrand);
        patientMapper.updateEntityFromDTO(patient, patientDto);
        Patient savePatient = patientRepository.save(patient);
        return patientMapper.toDto(savePatient);
    }

    @Override
    public void delete(UUID id) {
        if (!patientRepository.existsById(id))
            throw new RuntimeException("Patient not found with id: " + id);

        Patient patient = patientRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Patient not found with id: " + id));

        List<Session> sessions = patient.getSessions();
        sessions.forEach(session -> sessionService.delete(session.getId()));

        patientRepository.deleteById(id);
    }

    @Override
    public PatientDto activate(UUID patientId) {
        Patient patient = patientRepository.findByIdIncludingInactive(patientId)
                .orElseThrow(() -> new RuntimeException("Patient not found with id: " + patientId));
        patient.setActive(true);
        return patientMapper.toDto(patientRepository.save(patient));
    }

    @Override
    public PatientMeDto getMyPatient(UUID authId) {
        UserAccount ua = userAccountRepository.findByAuthId(authId)
                .orElseThrow(() -> new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.NOT_FOUND, "Account non exist"));

        UUID patientId = userAccountRepository.findPatientIdByUserAccountId(ua.getId())
                .orElseThrow(() -> new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.NOT_FOUND, "Patient not linked to this account"));


        PatientDto base = findById(patientId); // <- devuelve PatientDto

        PatientMeDto dto = new PatientMeDto();

        //by patient
        dto.setId(base.getId());
        dto.setName(base.getName());
        dto.setSurname(base.getSurname());
        dto.setDni(base.getDni());
        dto.setDateOfBirth(base.getDateOfBirth());
        dto.setAddress(base.getAddress());
        dto.setNumber(base.getNumber());
        dto.setBagBrand(base.getBagBrand());
        dto.setCustomConcentrations(base.getCustomConcentrations());

        //by user
        dto.setEmail(ua.getEmail());
        dto.setRole(ua.getRole());

        //by access
        var accesses = doctorPatientAccessRepository.findByPatientId(patientId);
        if (!accesses.isEmpty()) {
            String names = accesses.stream()
                .map(a -> a.getDoctor().getName() + " " + a.getDoctor().getSurname())
                .collect(java.util.stream.Collectors.joining(", "));
            dto.setDoctorName(names);
            dto.setLinkedDoctors(accesses.stream()
                .map(a -> new LinkedDoctorDto(
                    a.getDoctor().getId(),
                    a.getDoctor().getName(),
                    a.getDoctor().getSurname()
                ))
                .toList());
        }

        return dto;
    }

    @Override
    public void unlinkDoctor(UUID authId, UUID doctorId) {
        UserAccount ua = userAccountRepository.findByAuthId(authId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Account non exist"));

        UUID patientId = userAccountRepository.findPatientIdByUserAccountId(ua.getId())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Patient not linked to this account"));

        DoctorPatientAccess access = doctorPatientAccessRepository.findByDoctorIdAndPatientId(doctorId, patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Vínculo con médico no encontrado"));

        doctorPatientAccessRepository.delete(access);

        List<PatientInvitation> acceptedInvitations = patientInvitationRepository.findByPatientId(patientId).stream()
                .filter(inv -> inv.getDoctor() != null
                        && inv.getDoctor().getId().equals(doctorId)
                        && inv.getStatus() == InvitationStatus.ACCEPTED)
                .toList();

        for (PatientInvitation inv : acceptedInvitations) {
            inv.setStatus(InvitationStatus.REVOKED);
            patientInvitationRepository.save(inv);
        }

        LinkAudit audit = new LinkAudit();
        audit.setAction(LinkAuditAction.ACCESS_REVOKED);
        audit.setActorId(patientId);
        if (!acceptedInvitations.isEmpty()) {
            audit.setInvitation(acceptedInvitations.get(0));
        }
        linkAuditRepository.save(audit);
    }

    @Override
    public PatientDto updateBagBrand(UUID patientId, BagBrand bagBrand) {
        Patient patient = patientRepository.findById(patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Paciente no encontrado"));
        BagBrand effectiveBrand = bagBrand != null ? bagBrand : BagBrand.NEFRA;
        patient.setBagBrand(effectiveBrand);
        patient.getCustomConcentrations().removeIf(
                value -> effectiveBrand.getFixedConcentrations().stream().anyMatch(fixed -> sameConcentration(fixed, value))
        );
        return patientMapper.toDto(patientRepository.save(patient));
    }

    private void validateCustomConcentrations(List<Float> values, BagBrand bagBrand) {
        if (values == null || values.isEmpty()) return;

        Set<Float> fixedSet = (bagBrand != null ? bagBrand : BagBrand.NEFRA).getFixedConcentrations();
        Set<Integer> normalized = new HashSet<>();
        for (Float value : values) {
            if (value == null) {
                throw new IllegalArgumentException("custom concentration cannot be null");
            }
            if (value < 0.1f || value > 10.0f) {
                throw new IllegalArgumentException("custom concentrations must be between 0.1 and 10.0");
            }
            int key = Math.round(value * 10);
            if (Math.abs(value * 10 - key) > 0.0001f) {
                throw new IllegalArgumentException("custom concentrations must use one decimal");
            }
            if (fixedSet.stream().anyMatch(fixed -> sameConcentration(fixed, value))) {
                throw new IllegalArgumentException("custom concentrations cannot duplicate fixed concentrations");
            }
            if (!normalized.add(key)) {
                throw new IllegalArgumentException("custom concentrations cannot contain duplicates");
            }
        }
    }

    private boolean sameConcentration(float a, float b) {
        return Math.abs(a - b) < 0.0001f;
    }
}
