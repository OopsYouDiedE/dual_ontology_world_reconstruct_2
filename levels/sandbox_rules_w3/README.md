# Wave 3 Rule Sandbox Testbeds (`levels/sandbox_rules_w3/`)

Dedicated single-mechanic and cross-rule synergy testbeds for Wave 3 World-OS resident rules.

## Scenes
- `wainscot_rule_testbed.tscn` (`WainscotRuleTestbedLevel.gd`, built by `build_wainscot_rule_testbed.gd`): **C-02** single-mechanic testbed (direct ward breach & eviction, gap door bridging, auspicious start + 1.15m auto-trace + 0.45s corner coyote time, mid-ward break backlash).
- `synergy_c02_s02_testbed.tscn` (`SynergyC02S02TestbedLevel.gd`, built by `build_synergy_c02_s02_testbed.gd`): **C-02 × S-02** synergy testbed (quantum gap wall variant `Broken`/`Intact` anchored via `SwitchLamp3D` to bridge `WainscotChain3D` into `OminousWard3D`).
- `registry_rule_testbed.tscn` (`RegistryRuleTestbedLevel.gd`, built by `build_registry_rule_testbed.gd`): **I-01** single-mechanic testbed (3-choice diegetic guest ledger, name collision deregistration opening ghost passage, notary reissue restoring living gate).
- `synergy_i01_c01_testbed.tscn` (`SynergyI01C01TestbedLevel.gd`, built by `build_synergy_i01_c01_testbed.gd`): **I-01 × C-01** synergy testbed (deregistered guest refused by front desk checkout; must pass ghost gate to notary desk to restore living identity before completing C-01 checkout).
- `literal_rule_testbed.tscn` (`LiteralRuleTestbedLevel.gd`, built by `build_literal_rule_testbed.gd`): **C-03** single-mechanic testbed (`NO_FEET_ON_FLOOR` literal plaque violation on foot, mounting kinematic `LuggageCart3D` to glide across without violation and unlock exit).
- `synergy_i01_c03_testbed.tscn` (`SynergyI01C03TestbedLevel.gd`, built by `build_synergy_i01_c03_testbed.gd`): **I-01 × C-03** synergy testbed (deliberately colliding on `GuestLedger3D` to cross `NO_LIVING_ENTRY` hall as a deregistered ghost, then reissuing living status at `NotaryReissueDesk3D` to unlock living exit).
- `telegraph_rule_testbed.tscn` (`TelegraphRuleTestbedLevel.gd`, built by `build_telegraph_rule_testbed.gd`): **I-02** single-mechanic testbed (verbatim raw-syllable transmission opens sluice, hijacked blank-dot 2.5s cut-off abort, paraphrase 12s grid overload).
- `synergy_i02_s02_testbed.tscn` (`SynergyI02S02TestbedLevel.gd`, built by `build_synergy_i02_s02_testbed.gd`): **I-02 × S-02** synergy testbed (deliberate paraphrase blackout powers down distant always-lit anchor lamp, unanchoring S-02 doorway wall to shift open).
