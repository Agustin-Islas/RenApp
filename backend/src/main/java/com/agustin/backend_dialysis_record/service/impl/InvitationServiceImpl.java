package com.agustin.backend_dialysis_record.service.impl;

import com.agustin.backend_dialysis_record.dto.CreateInvitationDto;
import com.agustin.backend_dialysis_record.dto.InvitationDto;
import com.agustin.backend_dialysis_record.model.*;
import com.agustin.backend_dialysis_record.model.auth.UserAccount;
import com.agustin.backend_dialysis_record.model.auth.UserRole;
import com.agustin.backend_dialysis_record.repository.*;
import com.agustin.backend_dialysis_record.service.InvitationService;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.ArrayList;

@Service
public class InvitationServiceImpl implements InvitationService {

    private final PatientInvitationRepository invitationRepo;
    private final DoctorPatientAccessRepository accessRepo;
    private final LinkAuditRepository auditRepo;
    private final DoctorRepository doctorRepo;
    private final PatientRepository patientRepo;
    private final UserAccountRepository userAccountRepo;

    public InvitationServiceImpl(PatientInvitationRepository invitationRepo,
                                 DoctorPatientAccessRepository accessRepo,
                                 LinkAuditRepository auditRepo,
                                 DoctorRepository doctorRepo,
                                 PatientRepository patientRepo,
                                 UserAccountRepository userAccountRepo) {
        this.invitationRepo = invitationRepo;
        this.accessRepo = accessRepo;
        this.auditRepo = auditRepo;
        this.doctorRepo = doctorRepo;
        this.patientRepo = patientRepo;
        this.userAccountRepo = userAccountRepo;
    }

    @Override
    @Transactional
    public InvitationDto createInvitation(UUID doctorId, CreateInvitationDto dto) {
        Doctor doctor = doctorRepo.findById(doctorId)
                .orElseThrow(() -> new IllegalArgumentException("Doctor not found"));

        String normalizedEmail = normalizeEmail(dto.getPatientEmail());
        if (normalizedEmail == null && dto.getPatientDni() == null) {
            throw new IllegalArgumentException("Debe indicar el email o DNI del paciente");
        }

        Patient patient = null;
        if (normalizedEmail != null) {
            var uaOpt = userAccountRepo.findByNormalizedEmail(normalizedEmail);
            if (uaOpt.isPresent() && uaOpt.get().getPatient() != null) {
                patient = uaOpt.get().getPatient();
                if (accessRepo.existsByDoctorIdAndPatientId(doctorId, patient.getId())) {
                    throw new IllegalArgumentException("El paciente ya se encuentra vinculado a este médico");
                }
            }
        }

        boolean hasPending = invitationRepo.findByDoctorId(doctorId).stream()
                .anyMatch(i -> i.getStatus() == InvitationStatus.PENDING &&
                        ( (normalizedEmail != null && i.getPatientEmail() != null && i.getPatientEmail().equalsIgnoreCase(normalizedEmail)) ||
                          (dto.getPatientDni() != null && i.getPatientDni() != null && i.getPatientDni().equals(dto.getPatientDni())) ));

        if (hasPending) {
            throw new IllegalArgumentException("Ya existe una invitación pendiente para este paciente");
        }

        PatientInvitation inv = new PatientInvitation();
        inv.setDoctor(doctor);
        inv.setPatientDni(dto.getPatientDni());
        inv.setPatientEmail(normalizedEmail);
        
        if (patient != null) {
            inv.setPatient(patient);
        }

        invitationRepo.save(inv);

        logAudit(inv, LinkAuditAction.INVITATION_CREATED, doctorId);

        return toDto(inv);
    }

    @Override
    @Transactional
    public InvitationDto acceptInvitation(UUID invitationId, UUID patientId) {
        PatientInvitation inv = invitationRepo.findById(invitationId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Invitación no encontrada"));

        Patient patient = patientRepo.findById(patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Paciente no encontrado"));

        String patientEmail = userAccountRepo.findByPatient_Id(patientId)
                .map(UserAccount::getEmail)
                .orElse(null);

        assertPatientOwnsInvitation(inv, patient, patientEmail);

        if (inv.getStatus() != InvitationStatus.PENDING) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "La invitación ya fue procesada o no está pendiente");
        }

        if (inv.getExpiresAt() != null && inv.getExpiresAt().isBefore(LocalDateTime.now())) {
            inv.setStatus(InvitationStatus.EXPIRED);
            invitationRepo.save(inv);
            throw new ResponseStatusException(HttpStatus.GONE, "La invitación ha expirado");
        }

        inv.setStatus(InvitationStatus.ACCEPTED);
        inv.setPatient(patient);
        invitationRepo.save(inv);

        // Crear acceso
        if (!accessRepo.existsByDoctorIdAndPatientId(inv.getDoctor().getId(), patientId)) {
            DoctorPatientAccess access = new DoctorPatientAccess();
            access.setDoctor(inv.getDoctor());
            access.setPatient(patient);
            accessRepo.save(access);
        }

        logAudit(inv, LinkAuditAction.INVITATION_ACCEPTED, patientId);

        return toDto(inv);
    }

    @Override
    @Transactional
    public InvitationDto rejectInvitation(UUID invitationId, UUID patientId) {
        PatientInvitation inv = invitationRepo.findById(invitationId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Invitación no encontrada"));

        Patient patient = patientRepo.findById(patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Paciente no encontrado"));

        String patientEmail = userAccountRepo.findByPatient_Id(patientId)
                .map(UserAccount::getEmail)
                .orElse(null);

        assertPatientOwnsInvitation(inv, patient, patientEmail);

        if (inv.getStatus() != InvitationStatus.PENDING) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "La invitación ya fue procesada o no está pendiente");
        }

        if (inv.getExpiresAt() != null && inv.getExpiresAt().isBefore(LocalDateTime.now())) {
            inv.setStatus(InvitationStatus.EXPIRED);
            invitationRepo.save(inv);
            throw new ResponseStatusException(HttpStatus.GONE, "La invitación ha expirado");
        }

        inv.setStatus(InvitationStatus.REJECTED);
        invitationRepo.save(inv);

        logAudit(inv, LinkAuditAction.INVITATION_REJECTED, patientId);

        return toDto(inv);
    }

    @Override
    @Transactional
    public void revokeAccess(UUID doctorId, UUID patientId, UUID actorId) {
        DoctorPatientAccess access = accessRepo.findByDoctorIdAndPatientId(doctorId, patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Vínculo no encontrado"));

        accessRepo.delete(access);

        LinkAudit audit = new LinkAudit();
        audit.setAction(LinkAuditAction.ACCESS_REVOKED);
        audit.setActorId(actorId);
        auditRepo.save(audit);
    }

    @Override
    @Transactional
    public void revokeByInvitation(UUID invitationId, UUID actorAuthId) {
        UserAccount ua = userAccountRepo.findByAuthId(actorAuthId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Cuenta no encontrada"));

        PatientInvitation inv = invitationRepo.findById(invitationId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Invitación no encontrada"));

        UUID actorId;
        if (ua.getRole() == UserRole.PATIENT && ua.getPatient() != null) {
            assertPatientOwnsInvitation(inv, ua.getPatient(), ua.getEmail());
            actorId = ua.getPatient().getId();
        } else if (ua.getRole() == UserRole.DOCTOR && ua.getDoctor() != null) {
            if (!inv.getDoctor().getId().equals(ua.getDoctor().getId())) {
                throw new AccessDeniedException("No tenés permisos para revocar esta vinculación");
            }
            actorId = ua.getDoctor().getId();
        } else if (ua.getRole() == UserRole.ADMIN) {
            actorId = ua.getId();
        } else {
            throw new AccessDeniedException("No tenés permisos para revocar esta vinculación");
        }

        if (inv.getPatient() != null) {
            accessRepo.findByDoctorIdAndPatientId(inv.getDoctor().getId(), inv.getPatient().getId())
                    .ifPresent(accessRepo::delete);
        }

        inv.setStatus(InvitationStatus.REVOKED);
        invitationRepo.save(inv);

        logAudit(inv, LinkAuditAction.ACCESS_REVOKED, actorId);
    }

    @Override
    public List<InvitationDto> getPendingInvitationsForDoctor(UUID doctorId) {
        return invitationRepo.findByDoctorId(doctorId).stream()
                .filter(i -> i.getStatus() == InvitationStatus.PENDING)
                .map(this::toDto)
                .collect(Collectors.toList());
    }

    @Override
    @Transactional(readOnly = true)
    public List<InvitationDto> getInvitationsForPatient(UUID patientId, String ignoredEmail, Integer ignoredDni) {
        Patient patient = patientRepo.findById(patientId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Paciente no encontrado"));

        String realEmail = userAccountRepo.findByPatient_Id(patientId)
                .map(UserAccount::getEmail)
                .map(this::normalizeEmail)
                .orElse(null);

        List<PatientInvitation> list = new ArrayList<>(invitationRepo.findByPatientId(patientId));
        if (realEmail != null) {
            list.addAll(invitationRepo.findByPatientEmailIgnoreCase(realEmail));
        }
        if (patient.getDni() > 0) {
            list.addAll(invitationRepo.findByPatientDni(patient.getDni()));
        }

        return list.stream()
                .distinct()
                .map(this::toDto)
                .collect(Collectors.toList());
    }

    private void assertPatientOwnsInvitation(PatientInvitation inv, Patient patient, String patientEmail) {
        if (inv.getPatient() != null) {
            if (!inv.getPatient().getId().equals(patient.getId())) {
                throw new AccessDeniedException("Esta invitación no corresponde al paciente autenticado");
            }
            return;
        }

        String normalizedInvEmail = normalizeEmail(inv.getPatientEmail());
        String normalizedPatientEmail = normalizeEmail(patientEmail);
        boolean emailMatches = normalizedInvEmail != null && normalizedPatientEmail != null
                && normalizedInvEmail.equals(normalizedPatientEmail);
        boolean dniMatches = inv.getPatientDni() != null && inv.getPatientDni().equals(patient.getDni());

        if (!emailMatches && !dniMatches) {
            throw new AccessDeniedException("Esta invitación no corresponde al paciente autenticado");
        }
    }

    private String normalizeEmail(String email) {
        if (email == null) return null;
        String trimmed = email.trim().toLowerCase();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private void logAudit(PatientInvitation inv, LinkAuditAction action, UUID actorId) {
        LinkAudit audit = new LinkAudit();
        audit.setInvitation(inv);
        audit.setAction(action);
        audit.setActorId(actorId);
        auditRepo.save(audit);
    }

    private InvitationDto toDto(PatientInvitation inv) {
        InvitationDto dto = new InvitationDto();
        dto.setId(inv.getId());
        dto.setDoctorId(inv.getDoctor().getId());
        dto.setDoctorName(inv.getDoctor().getName()); // Asumiendo que doctor tiene getName()
        dto.setPatientDni(inv.getPatientDni());
        dto.setPatientEmail(inv.getPatientEmail());
        dto.setStatus(inv.getStatus());
        dto.setCreatedAt(inv.getCreatedAt());
        dto.setExpiresAt(inv.getExpiresAt());
        return dto;
    }
}
