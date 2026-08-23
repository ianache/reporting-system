package com.comsatel.cl2.reporting.operations;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatIllegalArgumentException;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class ConfiguredTenantRegistryTest {

    @Test
    void returnsTrimmedConfiguredTenantIdsAsAnImmutableSet() {
        var registry = new ConfiguredTenantRegistry(" TENANT-A, TENANT-B ");

        assertThat(registry.tenantIds()).containsExactlyInAnyOrder("TENANT-A", "TENANT-B");
        assertThatThrownBy(() -> registry.tenantIds().add("TENANT-C"))
                .isInstanceOf(UnsupportedOperationException.class);
    }

    @Test
    void rejectsBlankTenantConfiguration() {
        assertThatIllegalArgumentException()
                .isThrownBy(() -> new ConfiguredTenantRegistry(" , "))
                .withMessageContaining("tenant");
    }

    @Test
    void rejectsDuplicateTenantIdsAfterTrimming() {
        assertThatIllegalArgumentException()
                .isThrownBy(() -> new ConfiguredTenantRegistry("TENANT-A, TENANT-A"))
                .withMessageContaining("duplicate");
    }
}
