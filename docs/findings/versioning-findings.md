# Semantic model versioning

The PoC uses additive, backward-compatible semantic versions:

- V1: `distance.total`.
- V2: adds `distance.averageDaily`; V1 report definitions remain valid.
- V3: retains the V1 metric as a deprecated alias while new definitions use
  the expanded model.

`ReportDefinition` persists the semantic version with the report, and
`SemanticModelRegistryTest` verifies that an existing V1 definition validates
against the V3 compatibility surface. The selected strategy is versioned
semantic models with an explicit deprecation window; physical removal of a
deprecated metric is not allowed until all persisted definitions migrate.
