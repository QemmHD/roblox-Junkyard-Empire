# Phase 2 Wreck Pools and Recovery Probability Foundation

## Scope

This slice decides and commits a future crane recovery entirely on the server. It does not create a terminal, reveal reel, crane, map, client controller, remote endpoint, real persistence adapter, live sale path, commerce product, or multiplayer economy.

The authoritative sequence is:

```text
server selects pool and validates access/cost
  -> server resolves a seed
  -> deterministic pool/version namespaces select family and trim
  -> independent namespaces roll condition, damage, parts, originality, and history
  -> planning valuation reads all generated dimensions
  -> transaction commits one immutable RecoveryResult
  -> future presentation may reveal, but never determine, that result
```

## Explorer structure

```text
ReplicatedStorage
  Shared
    Config
      FloatConditionConfig
    Types
      FloatDistributionTypes
      RecoveryRarityTypes
      RecoveryResultTypes
      SalvageGuaranteeTypes
      WreckPoolDefinitionTypes
    Util
      DeepFreeze
    Validation
      FloatDistributionValidator
      RecoveryResultValidator
      WreckPoolValidator

ServerScriptService
  Server
    Definitions
      WreckPoolRegistry
      WreckPools
        MunicipalTowLoad
        InsuranceRecovery
        CollectorRecovery
    Services
      WeightedSelectionService
      FloatGenerationService
      PartGenerationService
      RecoveryValuationService
      SalvageGuaranteeService
      RecoveryRollService
      RecoveryGenerationService
      RecoveryService
      RecoverySimulationService
    Tests
      PhaseTwoWreckPoolTest
```

## RNG contract

The supplied server seed is derived with `wreck_pool:<poolId>:v<version>`. Decisions then use stable named streams including `wreck_family`, `wreck_trim`, `wreck_float`, `wreck_damage`, `wreck_parts`, `wreck_history`, and `wreck_originality`. Weighted entries are sorted by immutable entry ID before selection. No `math.random`, `Random.new`, client seed, client price, or client outcome is accepted.

The same seed plus the same pool definition/version reproduces the same outcome. Adding an unrelated decision in one namespace cannot consume another domain's stream.

## Float and condition contract

Float is continuous from 0 (preserved) to 1 (deteriorated). The initial player-facing planning bands remain configurable and are not declared final balance. Pool curves can be uniform, custom weighted buckets, bimodal, or truncated-normal-like. Part floats are mapped into PartDefinition-specific bounds and become immutable PartRecord identity. Mechanical health is separately computed from float, pool quality tendency, and damage; it is never used to rewrite float.

Vehicle/configuration rarity, condition, special history, component rarity, completeness, and value are separate rolls or calculations. A rare trim can be rough or miss its engine; a common trim can be exceptionally preserved or contain a rare component.

## Recovery and replay contract

`RecoveryService` accepts only operation ID, server-resolved player ID, and pool ID. It resolves timestamp, seed, access tier, canonical cost, balance, guarantee state, and generation internally. The seed source is invoked without request payload. Unexpected fields such as a submitted price, seed, or timestamp fail validation. The existing transaction boundary caches committed/rejected outcomes and rejects operation-ID reuse with a changed pool. Exact vehicle identity collisions are rejected before charging.

The `0.5.1-recovery-discovery-integration` descendant adds an optional server-only `onRecoveryPrepared` gate. After complete result validation, duplicate checks, and the final balance check, the memory transaction can require successful registration with inspection and provenance before charging or exposing a committed recovery. Exact integration retries are idempotent. This is a development-memory composition seam, not a durable cross-store transaction claim.

The current balance adapter is injected development memory. `FeatureFlags.Persistence`, `EconomyMutations`, `Acquisition`, and `RemoteEndpoints` remain false.

## Guarantee contract

Counters are explicit per pool: recoveries since the configured Rare+ vehicle/configuration tier and recoveries since a configured planning value. An activated rare guarantee filters eligible family/trim entries and records `rare_threshold` in the result. It does not alter condition, history, component float, or unrelated probabilities. High-value candidate-attempt configuration is supported and tested as a hook but is disabled in the three starter pools pending later economy review.

## Content limitation

The checked-in production registry intentionally still contains only the Ironclad Mule family because final additional vehicles are disabled in this slice. Three trim/configuration tiers exercise source odds, and synthetic weighted fixtures prove multi-entry family selection. Adding approved vehicle definitions later requires only registry-compatible pool entries; no probability-service change is required.
