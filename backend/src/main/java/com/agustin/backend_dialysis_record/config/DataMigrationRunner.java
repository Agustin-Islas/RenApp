package com.agustin.backend_dialysis_record.config;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Component
@Profile("!test")
public class DataMigrationRunner implements CommandLineRunner {

    private static final Logger log = LoggerFactory.getLogger(DataMigrationRunner.class);
    private final JdbcTemplate jdbcTemplate;

    public DataMigrationRunner(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    @Transactional
    public void run(String... args) {
        try {
            int sessionsUpdated = jdbcTemplate.update("UPDATE session SET concentration = 2.3 WHERE concentration = 2.4 OR concentration = 2.40");
            if (sessionsUpdated > 0) {
                log.info("Actualizadas {} sesiones con concentración 2.4 a 2.3", sessionsUpdated);
            }

            int redSessionsUpdated = jdbcTemplate.update("UPDATE session SET concentration = 4.25 WHERE concentration = 3.8 OR concentration = 3.80");
            if (redSessionsUpdated > 0) {
                log.info("Actualizadas {} sesiones con concentración 3.8 a 4.25", redSessionsUpdated);
            }

            try {
                int customConcUpdated = jdbcTemplate.update("UPDATE patient_custom_concentration SET concentration = 2.3 WHERE concentration = 2.4 OR concentration = 2.40");
                if (customConcUpdated > 0) {
                    log.info("Actualizadas {} concentraciones personalizadas de 2.4 a 2.3", customConcUpdated);
                }
                int redCustomConcDeleted = jdbcTemplate.update("DELETE FROM patient_custom_concentration WHERE concentration = 3.8 OR concentration = 3.80 OR concentration = 4.25");
                if (redCustomConcDeleted > 0) {
                    log.info("Eliminadas {} concentraciones personalizadas redundantes (3.8 / 4.25 ahora fija)", redCustomConcDeleted);
                }
            } catch (Exception e) {
                log.debug("Tabla patient_custom_concentration no requiere actualización o no existe: {}", e.getMessage());
            }

            // Limpieza de pacientes huérfanos generados por fallos en intentos fallidos de registro previos
            try {
                int orphanedPatients = jdbcTemplate.update(
                        "DELETE FROM patient WHERE id NOT IN (SELECT u.patient_id FROM user_account u WHERE u.patient_id IS NOT NULL) " +
                        "AND id NOT IN (SELECT s.patient_id FROM session s)"
                );
                if (orphanedPatients > 0) {
                    log.info("Eliminados {} registros de pacientes huérfanos (sin usuario ni sesiones asociadas)", orphanedPatients);
                }
            } catch (Exception e) {
                log.debug("Error en limpieza de pacientes huérfanos: {}", e.getMessage());
            }

            // Limpieza de doctores huérfanos generados por fallos en intentos fallidos de registro previos
            try {
                int orphanedDoctors = jdbcTemplate.update(
                        "DELETE FROM doctor WHERE id NOT IN (SELECT u.doctor_id FROM user_account u WHERE u.doctor_id IS NOT NULL) " +
                        "AND id NOT IN (SELECT p.doctor_id FROM patient p WHERE p.doctor_id IS NOT NULL)"
                );
                if (orphanedDoctors > 0) {
                    log.info("Eliminados {} registros de doctores huérfanos", orphanedDoctors);
                }
            } catch (Exception e) {
                log.debug("Error en limpieza de doctores huérfanos: {}", e.getMessage());
            }

            // Backfill y ajuste de clinicalDate para corte clínico 02:00 AM (ADR 0004)
            try {
                int clinicalDateUpdated = jdbcTemplate.update(
                        "UPDATE session SET clinical_date = CASE WHEN hour < '02:00:00' THEN date - INTERVAL '1 day' ELSE date END WHERE clinical_date IS NULL OR (hour >= '02:00:00' AND hour < '05:00:00' AND clinical_date <> date)"
                );
                if (clinicalDateUpdated > 0) {
                    log.info("Actualizadas {} sesiones con clinical_date (corte 02:00 AM)", clinicalDateUpdated);
                }
            } catch (Exception e) {
                log.debug("Error en backfill de clinical_date: {}", e.getMessage());
            }

            // Fix de bolsa nocturna para el 30/06/2026 (cargada erróneamente con bolsa 1 antes del fix de cálculo de día clínico)
            try {
                int nightBagFixed = jdbcTemplate.update(
                        "UPDATE session SET bag = 3 WHERE clinical_date = '2026-06-30' AND hour < '05:00:00' AND bag = 1"
                );
                if (nightBagFixed > 0) {
                    log.info("Corregido el número de bolsa del turno trasnoche del 30/06/2026 a bolsa = 3 (modificadas: {} sesiones)", nightBagFixed);
                }
            } catch (Exception e) {
                log.debug("Error en fix de bolsa nocturna 30/06: {}", e.getMessage());
            }

            // Fase 1 de deprecación: hacer password_hash nullable y limpiar valores dummy
            try {
                jdbcTemplate.execute(
                        "ALTER TABLE user_account ALTER COLUMN password_hash DROP NOT NULL"
                );
                int dummyCleared = jdbcTemplate.update(
                        "UPDATE user_account SET password_hash = NULL WHERE password_hash = 'dummy_hash'"
                );
                if (dummyCleared > 0) {
                    log.info("Limpiados {} registros con password_hash='dummy_hash' → NULL", dummyCleared);
                }
            } catch (Exception e) {
                log.debug("password_hash ya es nullable o no existe: {}", e.getMessage());
            }

            // Sincronización de severidad Nivel 1 para registros históricos con "dolor" / "duele" / "escalofríos" / "hemático"
            try {
                int severityBackfilled = jdbcTemplate.update(
                        "UPDATE session SET severity_level = 1 " +
                        "WHERE active = true AND (severity_level IS NULL OR severity_level <> 1) " +
                        "AND (LOWER(observations) LIKE '%dolor%' OR LOWER(observations) LIKE '%duele%' " +
                        "OR LOWER(observations) LIKE '%escalofr%' OR LOWER(observations) LIKE '%hematic%')"
                );
                if (severityBackfilled > 0) {
                    log.info("Recalculadas {} sesiones históricas a severidad Nivel 1 (dolor/alarma)", severityBackfilled);
                }
            } catch (Exception e) {
                log.debug("No se pudo recalcular severidad histórica: {}", e.getMessage());
            }

        } catch (Exception e) {
            log.warn("Excepción leve durante la migración automática de datos: {}", e.getMessage());
        }
    }
}
