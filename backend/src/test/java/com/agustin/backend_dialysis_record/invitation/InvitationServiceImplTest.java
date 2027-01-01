package com.agustin.backend_dialysis_record.invitation;

import com.agustin.backend_dialysis_record.dto.CreateInvitationDto;
import com.agustin.backend_dialysis_record.dto.InvitationDto;
import com.agustin.backend_dialysis_record.model.Doctor;
import com.agustin.backend_dialysis_record.model.DoctorPatientAccess;
import com.agustin.backend_dialysis_record.model.InvitationStatus;
import com.agustin.backend_dialysis_record.model.Patient;
import com.agustin.backend_dialysis_record.model.PatientInvitation;
import com.agustin.backend_dialysis_record.model.auth.UserAccount;
import com.agustin.backend_dialysis_record.model.auth.UserRole;
import com.agustin.backend_dialysis_record.repository.DoctorPatientAccessRepository;
import com.agustin.backend_dialysis_record.repository.DoctorRepository;
import com.agustin.backend_dialysis_record.repository.LinkAuditRepository;
import com.agustin.backend_dialysis_record.repository.PatientInvitationRepository;
import com.agustin.backend_dialysis_record.repository.PatientRepository;
import com.agustin.backend_dialysis_record.repository.UserAccountRepository;
import com.agustin.backend_dialysis_record.service.impl.InvitationServiceImpl;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
public class InvitationServiceImplTest {

    @Mock
    private PatientInvitationRepository invitationRepo;
    @Mock
    private DoctorPatientAccessRepository accessRepo;
    @Mock
    private LinkAuditRepository auditRepo;
    @Mock
    private DoctorRepository doctorRepo;
    @Mock
    private PatientRepository patientRepo;
    @Mock
    private UserAccountRepository userAccountRepo;

    @InjectMocks
    private InvitationServiceImpl invitationService;

    private UUID doctorId;
    private Doctor doctor;

    @BeforeEach
    void setUp() {
        doctorId = UUID.randomUUID();
        doctor = new Doctor();
        doctor.setId(doctorId);
        doctor.setName("Dr. House");
    }

    @Test
    void testCreateInvitation_Success() {
        // Arrange
        CreateInvitationDto dto = new CreateInvitationDto();
        dto.setPatientEmail("patient@example.com");
        dto.setPatientDni(12345678);

        when(doctorRepo.findById(doctorId)).thenReturn(Optional.of(doctor));
        when(userAccountRepo.findByNormalizedEmail("patient@example.com")).thenReturn(Optional.empty());

        // Act
        InvitationDto result = invitationService.createInvitation(doctorId, dto);

        // Assert
        assertNotNull(result);
        assertEquals("patient@example.com", result.getPatientEmail());
        
        ArgumentCaptor<PatientInvitation> invCaptor = ArgumentCaptor.forClass(PatientInvitation.class);
        verify(invitationRepo, times(1)).save(invCaptor.capture());
        PatientInvitation savedInv = invCaptor.getValue();
        assertEquals(doctor, savedInv.getDoctor());
        assertEquals(InvitationStatus.PENDING, savedInv.getStatus());
        
        verify(auditRepo, times(1)).save(any());
    }

    @Test
    void testAcceptInvitation_DifferentPatient_ThrowsAccessDenied() {
        UUID invId = UUID.randomUUID();
        UUID patientId = UUID.randomUUID();
        Patient patient = new Patient();
        patient.setId(patientId);
        patient.setDni(11111111);

        UserAccount ua = new UserAccount();
        ua.setEmail("real@example.com");

        PatientInvitation inv = new PatientInvitation();
        inv.setId(invId);
        inv.setDoctor(doctor);
        inv.setPatientEmail("other@example.com");
        inv.setPatientDni(99999999);
        inv.setStatus(InvitationStatus.PENDING);

        when(invitationRepo.findById(invId)).thenReturn(Optional.of(inv));
        when(patientRepo.findById(patientId)).thenReturn(Optional.of(patient));
        when(userAccountRepo.findByPatient_Id(patientId)).thenReturn(Optional.of(ua));

        assertThrows(AccessDeniedException.class, () -> invitationService.acceptInvitation(invId, patientId));
        verify(accessRepo, never()).save(any());
    }

    @Test
    void testAcceptInvitation_Expired_MarksExpiredAndThrows() {
        UUID invId = UUID.randomUUID();
        UUID patientId = UUID.randomUUID();
        Patient patient = new Patient();
        patient.setId(patientId);
        patient.setDni(12345678);

        PatientInvitation inv = new PatientInvitation();
        inv.setId(invId);
        inv.setDoctor(doctor);
        inv.setPatient(patient);
        inv.setStatus(InvitationStatus.PENDING);
        inv.setExpiresAt(LocalDateTime.now().minusHours(1));

        when(invitationRepo.findById(invId)).thenReturn(Optional.of(inv));
        when(patientRepo.findById(patientId)).thenReturn(Optional.of(patient));
        when(userAccountRepo.findByPatient_Id(patientId)).thenReturn(Optional.empty());

        assertThrows(ResponseStatusException.class, () -> invitationService.acceptInvitation(invId, patientId));
        assertEquals(InvitationStatus.EXPIRED, inv.getStatus());
        verify(invitationRepo).save(inv);
    }

    @Test
    void testGetInvitationsForPatient_IgnoresUntrustedQueryParams() {
        UUID patientId = UUID.randomUUID();
        Patient patient = new Patient();
        patient.setId(patientId);
        patient.setDni(22222222);

        UserAccount ua = new UserAccount();
        ua.setEmail("Real@Example.com");

        when(patientRepo.findById(patientId)).thenReturn(Optional.of(patient));
        when(userAccountRepo.findByPatient_Id(patientId)).thenReturn(Optional.of(ua));
        when(invitationRepo.findByPatientId(patientId)).thenReturn(List.of());
        when(invitationRepo.findByPatientEmailIgnoreCase("real@example.com")).thenReturn(List.of());
        when(invitationRepo.findByPatientDni(22222222)).thenReturn(List.of());

        invitationService.getInvitationsForPatient(patientId, "attacker@victim.com", 99999999);

        verify(invitationRepo).findByPatientEmailIgnoreCase("real@example.com");
        verify(invitationRepo).findByPatientDni(22222222);
        verify(invitationRepo, never()).findByPatientEmailIgnoreCase("attacker@victim.com");
        verify(invitationRepo, never()).findByPatientDni(99999999);
    }

    @Test
    void testRevokeByInvitation_ByLinkedPatient_DeletesAccessAndAudits() {
        UUID authId = UUID.randomUUID();
        UUID invId = UUID.randomUUID();
        UUID patientId = UUID.randomUUID();

        Patient patient = new Patient();
        patient.setId(patientId);

        UserAccount ua = new UserAccount();
        ua.setId(UUID.randomUUID());
        ua.setAuthId(authId);
        ua.setRole(UserRole.PATIENT);
        ua.setPatient(patient);

        PatientInvitation inv = new PatientInvitation();
        inv.setId(invId);
        inv.setDoctor(doctor);
        inv.setPatient(patient);
        inv.setStatus(InvitationStatus.ACCEPTED);

        DoctorPatientAccess access = new DoctorPatientAccess();
        access.setDoctor(doctor);
        access.setPatient(patient);

        when(userAccountRepo.findByAuthId(authId)).thenReturn(Optional.of(ua));
        when(invitationRepo.findById(invId)).thenReturn(Optional.of(inv));
        when(accessRepo.findByDoctorIdAndPatientId(doctorId, patientId)).thenReturn(Optional.of(access));

        invitationService.revokeByInvitation(invId, authId);

        assertEquals(InvitationStatus.REVOKED, inv.getStatus());
        verify(accessRepo).delete(access);
        verify(auditRepo).save(any());
    }
}
