# Opening 15m (`levels/opening_15m/`)

Modular 15-minute standard opening level built on the 1900 Liminal World-OS rule system (`docs/design/1900-rule-horror-design-bible.md`, `AcademyRuleBook.gd`, `RuleVocabulary.gd`).

## Modules
- `Opening15mRooms.gd`: Procedural 3D architectural shell, doorways, static colliders (Layer 1), and raycast-detectable environmental/rule cues (Layer 2) across 10 interconnected rooms (strictly <= 3 concurrent rules per room).
- `Opening15mRuleSim.gd`: Deterministic 1900 rule simulation (dual-sided Notice vs. Room 304 Charred Page, `P-02`, `P-04`, `S-01`, `S-02`, `S-03`, `S-05`, `T-01`, `T-02`, `U-02`, `C-01`, `C-03`, `I-04`, `I-05`, `D-03`, `B-01`), companion Hale synergy, and loss tracking.
- `Opening15mLevel.gd`: `AcademyLevelBase` subclass wiring `AcademyLevelRuntime`, `AcademyFurnitureCatalog`, Epistemic-Firewall-safe dialogues, Hale's `>= 4.0s` telegraph route, and real `RoguePlayer` input/physics.
