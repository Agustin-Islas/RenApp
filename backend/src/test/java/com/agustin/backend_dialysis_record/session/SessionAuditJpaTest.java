package com.agustin.backend_dialysis_record.session;

import com.agustin.backend_dialysis_record.model.Patient;
import com.agustin.backend_dialysis_record.model.Session;
import com.agustin.backend_dialysis_record.repository.PatientRepository;
import com.agustin.backend_dialysis_record.repository.SessionRepository;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.jdbc.AutoConfigureTestDatabase;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.*;

@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@ActiveProfiles("test")
@DisplayName("Session JPA — Inmutabilidad de createdAt y comportamiento de updatedAt")
class SessionAuditJpaTest {

    @Autowired
    private PatientRepository patientRepository;

    @Autowired
    private SessionRepository sessionRepository;

    @Autowired
    private EntityManager entityManager;

    @Test
    @DisplayName("createdAt persiste en alta con updatedAt=null, y createdAt permanece inmutable al actualizar")
    void createdAtInmutable_updatedAtSoloEnEdicion() {
        Patient patient = new Patient("Ana", "Ruiz", 30111222,
                LocalDate.of(1980, 5, 10), "Calle 1", 11223344L);
        patient = patientRepository.saveAndFlush(patient);

        OffsetDateTime originalCreatedAt = OffsetDateTime.of(2026, 12, 10, 14, 0, 0, 0, ZoneOffset.UTC);
        Session session = new Session(
                LocalDate.of(2026, 12, 10), LocalTime.of(13, 30),
                1, 1.5f, 2000, 2200, "Claro"
        );
        session.setPatient(patient);
        session.setCreatedAt(originalCreatedAt);
        session = sessionRepository.saveAndFlush(session);
        entityManager.clear();

        Session loaded = sessionRepository.findById(session.getId()).orElseThrow();
        assertEquals(originalCreatedAt.toInstant(), loaded.getCreatedAt().toInstant());
        assertNull(loaded.getUpdatedAt());

        OffsetDateTime attemptedOverwrite = OffsetDateTime.of(2020, 1, 1, 0, 0, 0, 0, ZoneOffset.UTC);
        OffsetDateTime editTime = OffsetDateTime.of(2026, 12, 11, 9, 15, 0, 0, ZoneOffset.UTC);
        loaded.setCreatedAt(attemptedOverwrite);
        loaded.setUpdatedAt(editTime);
        loaded.setObservations("Ligeramente lento");
        sessionRepository.saveAndFlush(loaded);
        entityManager.clear();

        Session reloaded = sessionRepository.findById(session.getId()).orElseThrow();
        assertEquals(originalCreatedAt.toInstant(), reloaded.getCreatedAt().toInstant(),
                "created_at debe permanecer inmutable en base de datos (updatable = false)");
        assertNotNull(reloaded.getUpdatedAt());
        assertEquals(editTime.toInstant(), reloaded.getUpdatedAt().toInstant());
    }
}
