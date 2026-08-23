const configuredTenantIds = () => [...new Set(
  (process.env.CUBE_TENANT_IDS || 'TENANT-A')
    .split(',')
    .map((tenantId) => tenantId.trim())
    .filter(Boolean),
)];

module.exports = {
  scheduledRefreshContexts: () => configuredTenantIds()
    .map((tenantId) => ({ securityContext: { tenant_id: tenantId } })),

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
