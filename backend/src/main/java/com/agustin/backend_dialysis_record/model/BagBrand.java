package com.agustin.backend_dialysis_record.model;

import java.util.Set;

/**
 * Perfiles de concentraciones estándar por proveedor de bolsas de DPCA.
 */
public enum BagBrand {
    NEFRA("Nefra", 2.3f),
    BAXTER("Baxter", 2.5f);

    private final String displayName;
    private final float greenConcentration;

    BagBrand(String displayName, float greenConcentration) {
        this.displayName = displayName;
        this.greenConcentration = greenConcentration;
    }

    public String getDisplayName() {
        return displayName;
    }

    public float getGreenConcentration() {
        return greenConcentration;
    }

    public Set<Float> getFixedConcentrations() {
        return Set.of(1.5f, greenConcentration, 4.25f);
    }
}
