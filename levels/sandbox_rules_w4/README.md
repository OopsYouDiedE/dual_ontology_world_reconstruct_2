# Wave 4 Rule Sandbox Testbeds (`levels/sandbox_rules_w4/`)

Dedicated single-mechanic and cross-rule synergy testbeds for Wave 4 World-OS resident rules.

## Scenes
- `hilbert_rule_testbed.tscn` (`HilbertRuleTestbedLevel.gd`, built by `build_hilbert_rule_testbed.gd`): **M-01** single-mechanic testbed (shifting copper doorplates `n -> n+1` to extrude Room 1, anti-entombment lock inside Room 1, reverting `n+1 -> n` to clear `debt_m01` and unlock corridor exit).
- `synergy_m01_b01_testbed.tscn` (`SynergyM01B01TestbedLevel.gd`, built by `build_synergy_m01_b01_testbed.gd`): **M-01 × B-01** synergy testbed (extruding Room 1 trips B-01 `balance_liquidation` via `debt_m01`; exiting Room 1 and reverting doorplates home clears `debt_m01` and lifts liquidation on the exact same tick).
- `supercooled_rule_testbed.tscn` (`SupercooledRuleTestbedLevel.gd`, built by `build_supercooled_rule_testbed.gd`): **P-07** single-mechanic testbed (Solution A breath-hold quiet tiptoe without freezing; fragile prop bump flash-freeze; Solution B remote pebble nucleation freezing toxic pool into an ice bridge).
- `synergy_p07_s05_testbed.tscn` (`SynergyP07S05TestbedLevel.gd`, built by `build_synergy_p07_s05_testbed.gd`): **P-07 × S-05** synergy testbed (flash-freezing hall seals main exit with ice; player dwells 2.8s in adjacent S-05 revolving door to escape via unfrozen layer 1).
- `celestial_rule_testbed.tscn` (`CelestialRuleTestbedLevel.gd`, built by `build_celestial_rule_testbed.gd`): **T-03** single-mechanic testbed (off-alignment pry +30s backlash, brass armillary calibration opening 180s tidal stairs, safe coffer unlock, final 45s warning, safe emergency-shaft evacuation on submergence).
- `synergy_t03_t01_testbed.tscn` (`SynergyT03T01TestbedLevel.gd`, built by `build_synergy_t03_t01_testbed.gd`): **T-03 × T-01** synergy testbed (align stars to claim star coffer in crypt, then escape through T-01 resonance gate during a safe non-double-tick pendulum window).
- `dry_plate_rule_testbed.tscn` (`DryPlateRuleTestbedLevel.gd`, built by `build_dry_plate_rule_testbed.gd`): **M-02** single-mechanic testbed (capture door archetype, 15s zero-CSG double-exposure doorway, expiry truncation safe knockback, darkroom recoating).
- `synergy_m02_t03_testbed.tscn` (`SynergyM02T03TestbedLevel.gd`, built by `build_synergy_m02_t03_testbed.gd`): **M-02 × T-03** synergy testbed (capture door archetype in observatory, align armillary to descend tidal crypt, double-expose crypt dead-end wall before submergence).
