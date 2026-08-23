module.exports = {
  // PoC refresh contexts. Production should derive these from the tenant
  // registry rather than maintaining a static list.
  scheduledRefreshContexts: () => [
    { securityContext: { tenant_id: 'TENANT-A' } },
    { securityContext: { tenant_id: 'TENANT-001' } },
    { securityContext: { tenant_id: 'TENANT-002' } },
    { securityContext: { tenant_id: 'TENANT-003' } },
    { securityContext: { tenant_id: 'TENANT-004' } },
    { securityContext: { tenant_id: 'TENANT-005' } },
  ],

  // Keep Cube cache/application isolation aligned with the trusted tenant claim.
  contextToAppId: ({ securityContext }) => {
    if (!securityContext || !securityContext.tenant_id) {
      throw new Error('tenant_id is required in the Cube security context');
    }
    return `CL2_REPORTING_${securityContext.tenant_id}`;
  },

  // Enforce tenant scope even when a caller sends a conflicting query filter.
  queryRewrite: (query, { securityContext }) => {
    if (!securityContext || !securityContext.tenant_id) {
      throw new Error('tenant_id is required in the Cube security context');
    }
    query.filters = query.filters || [];
    query.filters.push({
      member: 'unit_daily_activity.tenant_id',
      operator: 'equals',
      values: [securityContext.tenant_id],
    });
    return query;
  },
};
