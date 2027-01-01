package com.agustin.backend_dialysis_record.model;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.UUID;

/**
 * Registro append-only de una medición o hito clínico basal del paciente.
 * Permite reconstruir el estado clínico retrospectivo a cualquier fecha y su evolución.
 */
@Entity
@Table(name = "patient_clinical_entry")
@Getter
@Setter
@NoArgsConstructor
public class PatientClinicalEntry {

    @Id
    @Column(nullable = false, updatable = false)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "patient_id", nullable = false)
    private Patient patient;

    @Enumerated(EnumType.STRING)
    @Column(name = "metric_type", nullable = false, length = 40)
    private ClinicalMetricType metricType;

    @Column(name = "recorded_date", nullable = false)
    private LocalDate recordedDate;

    @Column(name = "primary_value")
    private Double primaryValue;

    @Column(name = "secondary_value")
    private Double secondaryValue;

    @Column(name = "category_value", length = 60)
    private String categoryValue;

    @Column(name = "text_value", length = 300)
    private String textValue;

    @Column(name = "recorded_by_doctor_id")
    private UUID recordedByDoctorId;

    @Column(name = "recorded_by_name", length = 120)
    private String recordedByName;

    @Column(name = "created_at", nullable = false, updatable = false)
    private OffsetDateTime createdAt;

    @PrePersist
    public void prePersist() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = OffsetDateTime.now(ZoneOffset.UTC);
    }
}
