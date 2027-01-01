package com.agustin.backend_dialysis_record.model;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

import java.text.Normalizer;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Locale;
import java.util.UUID;

@Entity
@Getter
@Setter
@NoArgsConstructor
@SQLDelete(sql = "UPDATE session SET active = false WHERE id = ?")
@SQLRestriction("active = true")
public class Session {
    public static final LocalTime CLINICAL_CUTOFF = LocalTime.of(2, 0);

    @Id
    @Column(nullable = false, updatable = false)
    private UUID id;

    @Column(nullable = false)
    private boolean active = true;

    private LocalDate date;
    private LocalTime hour;
    
    @Column(name = "clinical_date")
    private LocalDate clinicalDate;

    private int bag;
    private float concentration;
    private int infusion;
    private int drainage;
    private int partial;
    @Column(length = 500)
    private String observations;
    
    @Column(name = "severity_level")
    private Integer severityLevel;

    @Column(name = "created_at", updatable = false)
    private OffsetDateTime createdAt;

    @Column(name = "updated_at")
    private OffsetDateTime updatedAt;
    
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "patient_id", nullable = false)
    private Patient patient;

    public Session(LocalDate date, LocalTime hour, int bag, float concentration,
                   int infusion, int drainage, String observations) {
        this.date = date;
        this.hour = hour;
        this.bag = bag;
        this.concentration = concentration;
        this.infusion = infusion;
        this.drainage = drainage;
        this.observations = observations;
    }

    public LocalDate getClinicalDate() {
        if (clinicalDate == null && date != null) {
            computeClinicalDate();
        }
        return clinicalDate != null ? clinicalDate : date;
    }

    @PrePersist
    public void prePersist() {
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = OffsetDateTime.now(ZoneOffset.UTC);
        computePartial();
        computeClinicalDate();
        computeSeverityLevel();
    }

    private void computePartial() {
        this.partial = this.infusion - this.drainage;
    }

    public void computeClinicalDate() {
        if (this.date != null && this.hour != null && this.hour.isBefore(CLINICAL_CUTOFF)) {
            this.clinicalDate = this.date.minusDays(1);
        } else if (this.date != null) {
            this.clinicalDate = this.date;
        }
    }
    
    private void computeSeverityLevel() {
        if (this.observations == null || this.observations.trim().isEmpty()) {
            this.severityLevel = 3;
            return;
        }

        String obs = normalizeForKeywordMatch(this.observations);

        // Nivel 1: Crítico / Sospecha de infección o dolor (Rojo)
        String[] level1Keywords = {
                "turbio", "turbia", "turbidez", "sangre", "rojo", "roja",
                "fiebre", "pus", "caliente", "infeccion", "sucio", "sucia",
                "niebla", "supura", "dolor", "duele", "escalofrios",
                "vomito", "nausea", "mal olor", "fetido", "olor fuerte",
                "hematico", "hematica", "purulento", "secrecion", "no drena nada"
        };
        for (String keyword : level1Keywords) {
            if (obs.contains(keyword)) {
                this.severityLevel = 1;
                return;
            }
        }

        // Nivel 2: Mecánico / Advertencia (Amarillo)
        String[] level2Keywords = {
                "mareo", "lento", "tapado", "tapon", "fuga", "molestia",
                "tiron", "espeso", "obstruido", "fibrina", "coagulo",
                "hilos", "brida", "demora", "pinzamiento", "acodado",
                "ardor", "picazon", "humedo"
        };
        for (String keyword : level2Keywords) {
            if (obs.contains(keyword)) {
                this.severityLevel = 2;
                return;
            }
        }

        // Nivel 3: Informativo (Azul/Gris)
        this.severityLevel = 3;
    }

    private static String normalizeForKeywordMatch(String raw) {
        String normalized = Normalizer.normalize(raw, Normalizer.Form.NFD);
        return normalized.replaceAll("\\p{M}+", "").toLowerCase(Locale.ROOT);
    }

    @PreUpdate
    public void preUpdate() {
        computePartial();
        computeClinicalDate();
        computeSeverityLevel();
    }

}
