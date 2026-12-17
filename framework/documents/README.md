# Documents & Unified Newspaper Core (`framework/documents/`)

Canonical runtime data layer for the 1900s–1920s Eastern Empire (`承宪十一年（1922）`) press ecosystem (**53 canonical presses**: `NP-01`..`NP-52` and `SP-01`).

## Modules

### Existing SSOT Contracts (Frozen)
- `EmpireSystemSchema.gd` — Canonical 53-press ecosystem (`get_press_ecosystem()`, `get_press()`), 9 factions, 7 contested nodes, 5 ideological currents, and 3 cross-cutting incidents.
- `NewspaperIssueData.gd` — Structured `Resource` model for a single newspaper issue (`front_page`, `body_sections`, `censorship_stamps`, `fuseji_markers`, `node_ids`, `stakeholder_factions`).
- `NewspaperCatalog.gd` — Built-in playable issues (`ISSUE_METRO_047`, `ISSUE_ACADEMY_012`, `ISSUE_IMPERIAL_TIMES_4812`, `ISSUE_JIANGHAI_CHRONICLE_2891`, `ISSUE_LINGNAN_GUARDIAN_4219`, `ISSUE_DELAYED_GAZETTE_094`).

### Unified Wave 4 Core
- `NewspaperArchiveLoader.gd` — Unifies built-in `NewspaperCatalog` issues with dated JSON archives under `artifacts/press/` via `FileAccess.open` + `JSON.parse_string`, validating press codes against `EmpireSystemSchema.get_press_ecosystem()` and rejecting malformed or non-canonical records cleanly.
- `NewspaperClueExtractor.gd` — Extracts standardized clue dictionaries (`clue_id`, `issue_id`, `press_code`, `rule_hint_id`, `incident_id`, `summary`, `requires_lamp_verification`, `reenactment_predicate`) from article rule hints, `fuseji_markers`, `censorship_stamps`, and archive front selections.
- `NewspaperSessionState.gd` — Tracks `collected_issues`, `read_issues`, and `lamp_verified_clues`, enforcing Rule I-03 (clues read in darkness remain `unverified`; inspecting under active light promotes them to `verified` and emits `clue_verified(clue_id)`), and exports blackboard facts via `to_world_facts()`.

## Verification

```bash
python3 -B tests/repo/ssot_lint.py
godot --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/framework/newspaper_unified_system_test.gd -- --no-mouse-capture --no-rule-save
```
