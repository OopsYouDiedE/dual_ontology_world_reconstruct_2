# Multi-Rule & Extended Rule E2E Tests (`tests/e2e_rules/`)

Dedicated end-to-end verification suites for multi-rule concurrent gauntlets and Wave 3 / Wave 4 World-OS rule testbeds (kept separate from `tests/e2e/` to keep both directories well under the `layout.toml` `max_per_dir = 25` limit).

## Three-Rule Concurrent Gauntlets
- `multi_rule_pack_a_test.gd` — Pack A (`levels/sandbox_multi_rules/`): `C-01 × S-02 × B-01`, `U-02 × S-06 × P-03`, `I-01 × C-03 × S-07`
- `multi_rule_pack_b_test.gd` — Pack B (`levels/sandbox_multi_rules_b/`): 3-rule concurrent gauntlets

## Wave 3 & Wave 4 Rule E2E Testbeds (Migrated via `addons/path_guard/move.gd`)
- `wainscot_rule_testbed_test.gd` — `C-02` & `C-02 × S-06`
- `registry_rule_testbed_test.gd` — `I-01` & `I-01 × C-01`
- `literal_rule_testbed_test.gd` — `C-03` & `I-01 × C-03`
- `telegraph_rule_testbed_test.gd` — `I-02` & `I-02 × I-03`
- `hilbert_rule_testbed_test.gd` — `M-01` & `M-01 × B-01`
- `supercooled_rule_testbed_test.gd` — `P-07` & `P-07 × T-01`
- `celestial_rule_testbed_test.gd` — `T-03` & `T-03 × S-06`
- `dry_plate_rule_testbed_test.gd` — `M-02` & `M-02 × S-02`
- `counting_daemon_testbed_test.gd` — `D-04` & `D-04 × P-07`
- `linear_patrol_testbed_test.gd` — `D-02` & `D-02 × S-07`
- `essence_rule_testbed_test.gd` — `E-02` & `E-02 × B-01`
