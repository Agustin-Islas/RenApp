package com.agustin.backend_dialysis_record.security;

import com.agustin.backend_dialysis_record.controller.PatientClinicalController;
import com.agustin.backend_dialysis_record.dto.PatientClinicalSummaryDto;
import com.agustin.backend_dialysis_record.dto.PatientDto;
import com.agustin.backend_dialysis_record.model.BagBrand;
import com.agustin.backend_dialysis_record.repository.UserAccountRepository;
import com.agustin.backend_dialysis_record.security.authorization.AuthzService;
import com.agustin.backend_dialysis_record.service.PatientClinicalService;
import com.agustin.backend_dialysis_record.service.PatientService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(PatientClinicalController.class)
@Import(SecurityConfig.class)
@AutoConfigureMockMvc
@DisplayName("PatientClinicalController — Seguridad de ficha clínica y marca")
class PatientClinicalControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private PatientClinicalService patientClinicalService;
    @MockitoBean
    private PatientService patientService;
    @MockitoBean
    private UserAccountRepository userAccountRepository;
    @MockitoBean(name = "authz")
    private AuthzService authzService;
    @MockitoBean
    private JwtDecoder jwtDecoder;

    private final UUID patientId = UUID.fromString("11111111-1111-1111-1111-111111111111");
    private final UUID authId = UUID.fromString("22222222-2222-2222-2222-222222222222");

    @Test
    @DisplayName("Paciente puede leer su ficha clínica (200) pero recibe 403 al intentar editarla")
    void pacienteLeeFichaPeroNoEdita() throws Exception {
        when(authzService.canAccessPatient(patientId)).thenReturn(true);
        when(authzService.isDoctorOrAdmin()).thenReturn(false);
        when(patientClinicalService.getClinicalSummary(eq(patientId), any()))
                .thenReturn(new PatientClinicalSummaryDto());

        mockMvc.perform(get("/api/patients/" + patientId + "/clinical-entries")
                        .with(jwt().jwt(j -> j.subject(authId.toString()))))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/patients/" + patientId + "/clinical-entries/batch")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"entries\":[]}")
                        .with(jwt().jwt(j -> j.subject(authId.toString()))))
                .andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("Doctor autorizado puede guardar ficha clínica (200)")
    void doctorGuardaFicha() throws Exception {
        when(authzService.isDoctorOrAdmin()).thenReturn(true);
        when(authzService.canAccessPatient(patientId)).thenReturn(true);
        when(patientClinicalService.addClinicalEntries(eq(patientId), any(), eq(authId)))
                .thenReturn(new PatientClinicalSummaryDto());

        mockMvc.perform(post("/api/patients/" + patientId + "/clinical-entries/batch")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"bagBrand\":\"BAXTER\",\"entries\":[]}")
                        .with(jwt().jwt(j -> j.subject(authId.toString()))))
                .andExpect(status().isOk());
    }

    @Test
    @DisplayName("Paciente o doctor autorizado puede actualizar marca de bolsas (200)")
    void autorizadoActualizaMarca() throws Exception {
        when(authzService.canAccessPatient(patientId)).thenReturn(true);
        PatientDto dto = new PatientDto();
        dto.setId(patientId);
        dto.setBagBrand(BagBrand.BAXTER);
        when(patientService.updateBagBrand(patientId, BagBrand.BAXTER)).thenReturn(dto);

        mockMvc.perform(patch("/api/patients/" + patientId + "/bag-brand")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"bagBrand\":\"BAXTER\"}")
                        .with(jwt().jwt(j -> j.subject(authId.toString()))))
                .andExpect(status().isOk());
    }
}
