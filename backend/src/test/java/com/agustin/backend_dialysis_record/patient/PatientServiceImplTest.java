package com.agustin.backend_dialysis_record.patient;

import com.agustin.backend_dialysis_record.dto.PatientDto;
import com.agustin.backend_dialysis_record.dto.PatientMeDto;
import com.agustin.backend_dialysis_record.mapper.PatientMapper;
import com.agustin.backend_dialysis_record.model.Doctor;
import com.agustin.backend_dialysis_record.model.DoctorPatientAccess;
import com.agustin.backend_dialysis_record.model.InvitationStatus;
import com.agustin.backend_dialysis_record.model.LinkAudit;
import com.agustin.backend_dialysis_record.model.LinkAuditAction;
import com.agustin.backend_dialysis_record.model.Patient;
import com.agustin.backend_dialysis_record.model.PatientInvitation;
import com.agustin.backend_dialysis_record.model.auth.UserAccount;
import com.agustin.backend_dialysis_record.model.auth.UserRole;
import com.agustin.backend_dialysis_record.repository.DoctorPatientAccessRepository;
import com.agustin.backend_dialysis_record.repository.LinkAuditRepository;
import com.agustin.backend_dialysis_record.repository.PatientInvitationRepository;
import com.agustin.backend_dialysis_record.repository.PatientRepository;
import com.agustin.backend_dialysis_record.repository.UserAccountRepository;
import com.agustin.backend_dialysis_record.service.impl.PatientServiceImpl;
import com.agustin.backend_dialysis_record.service.impl.SessionServiceImpl;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@DisplayName("PatientServiceImpl — Perfil y desvinculación de médico")
class PatientServiceImplTest {

    @Mock
    private PatientRepository patientRepository;
    @Mock
    private UserAccountRepository userAccountRepository;
    @Mock
    private DoctorPatientAccessRepository doctorPatientAccessRepository;
    @Mock
    private PatientInvitationRepository patientInvitationRepository;
    @Mock
    private LinkAuditRepository linkAuditRepository;
    @Mock
    private PatientMapper patientMapper;
    @Mock
    private SessionServiceImpl sessionService;

    @InjectMocks
    private PatientServiceImpl service;

    private UUID authId;
    private UUID userAccountId;
    private UUID patientId;
    private UUID doctorId;
    private UserAccount userAccount;
    private Doctor doctor;
    private Patient patient;

    @BeforeEach
    void setUp() {
        authId = UUID.randomUUID();
        userAccountId = UUID.randomUUID();
        patientId = UUID.randomUUID();
        doctorId = UUID.randomUUID();

        doctor = new Doctor();
        doctor.setId(doctorId);
        doctor.setName("María");
        doctor.setSurname("Gómez");

        patient = new Patient();
        patient.setId(patientId);
        patient.setName("Juan");
        patient.setSurname("Pérez");

        userAccount = new UserAccount();
        userAccount.setId(userAccountId);
        userAccount.setAuthId(authId);
        userAccount.setEmail("juan@ejemplo.com");
        userAccount.setRole(UserRole.PATIENT);
        userAccount.setPatient(patient);
    }

    @Test
    @DisplayName("getMyPatient incluye linkedDoctors y doctorName")
    void getMyPatient_incluyeLinkedDoctors() {
        DoctorPatientAccess access = new DoctorPatientAccess();
        access.setId(UUID.randomUUID());
        access.setDoctor(doctor);
        access.setPatient(patient);

        PatientDto baseDto = new PatientDto();
        baseDto.setId(patientId);
        baseDto.setName("Juan");
        baseDto.setSurname("Pérez");

        when(userAccountRepository.findByAuthId(authId)).thenReturn(Optional.of(userAccount));
        when(userAccountRepository.findPatientIdByUserAccountId(userAccountId)).thenReturn(Optional.of(patientId));
        when(patientRepository.findById(patientId)).thenReturn(Optional.of(patient));
        when(patientMapper.toDto(patient)).thenReturn(baseDto);
        when(doctorPatientAccessRepository.findByPatientId(patientId)).thenReturn(List.of(access));

        PatientMeDto me = service.getMyPatient(authId);

        assertEquals("María Gómez", me.getDoctorName());
        assertEquals(1, me.getLinkedDoctors().size());
        assertEquals(doctorId, me.getLinkedDoctors().get(0).getId());
        assertEquals("María", me.getLinkedDoctors().get(0).getName());
        assertEquals("Gómez", me.getLinkedDoctors().get(0).getSurname());
    }

    @Test
    @DisplayName("unlinkDoctor elimina acceso, revoca invitación aceptada y audita")
    void unlinkDoctor_revocaAccesoYAudita() {
        DoctorPatientAccess access = new DoctorPatientAccess();
        access.setId(UUID.randomUUID());
        access.setDoctor(doctor);
        access.setPatient(patient);

        PatientInvitation accepted = new PatientInvitation();
        accepted.setId(UUID.randomUUID());
        accepted.setDoctor(doctor);
        accepted.setPatient(patient);
        accepted.setStatus(InvitationStatus.ACCEPTED);

        when(userAccountRepository.findByAuthId(authId)).thenReturn(Optional.of(userAccount));
        when(userAccountRepository.findPatientIdByUserAccountId(userAccountId)).thenReturn(Optional.of(patientId));
        when(doctorPatientAccessRepository.findByDoctorIdAndPatientId(doctorId, patientId))
                .thenReturn(Optional.of(access));
        when(patientInvitationRepository.findByPatientId(patientId)).thenReturn(List.of(accepted));

        service.unlinkDoctor(authId, doctorId);

        verify(doctorPatientAccessRepository).delete(access);
        assertEquals(InvitationStatus.REVOKED, accepted.getStatus());
        verify(patientInvitationRepository).save(accepted);

        ArgumentCaptor<LinkAudit> auditCaptor = ArgumentCaptor.forClass(LinkAudit.class);
        verify(linkAuditRepository).save(auditCaptor.capture());
        assertEquals(LinkAuditAction.ACCESS_REVOKED, auditCaptor.getValue().getAction());
        assertEquals(patientId, auditCaptor.getValue().getActorId());
        assertEquals(accepted, auditCaptor.getValue().getInvitation());
    }

    @Test
    @DisplayName("unlinkDoctor lanza 404 si el vínculo no existe")
    void unlinkDoctor_sinVinculo_retorna404() {
        when(userAccountRepository.findByAuthId(authId)).thenReturn(Optional.of(userAccount));
        when(userAccountRepository.findPatientIdByUserAccountId(userAccountId)).thenReturn(Optional.of(patientId));
        when(doctorPatientAccessRepository.findByDoctorIdAndPatientId(doctorId, patientId))
                .thenReturn(Optional.empty());

        ResponseStatusException ex = assertThrows(ResponseStatusException.class,
                () -> service.unlinkDoctor(authId, doctorId));

        assertEquals(HttpStatus.NOT_FOUND, ex.getStatusCode());
    }
}
