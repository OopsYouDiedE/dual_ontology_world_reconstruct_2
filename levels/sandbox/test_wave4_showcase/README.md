# Wave 4 Dream-City & Ecology Sandbox Showcase Hall

F6-runnable 5-zone showcase hall under `levels/sandbox/test_wave4_showcase/` integrating all Wave 4 subsystems without modifying `levels/sandbox/test_综合_交互演示厅/`.

## Zones & Controls

- **`M`**: Open `ShowcaseDirectory` modal (registered with `/root/WindowFocusMouseGuard`) to teleport between Hub (`0`) and Zones `1–5`.
- **`F5`**: Soft-reset the current zone (including `ParityReenactmentScenario` bulkhead rollback in Zone 3).
- **Zone 1 — Press & Lamp Verification Kiosk**: `BroadsheetStack` (`imperial_times_1922_4812`) + `DeskLamp` + `NewspaperInspectionBridge` (`E` to toggle lamp / inspect broadsheet under Rule I-03).
- **Zone 2 — Unified Physics & Counterweight Lab**: `PhysicalObjectProfile` presets (`paper_bundle.tres`, `oak_desk.tres`, `iron_handcart.tres`) + live `PhysicsCalculator` readout (`P` to cycle specimens).
- **Zone 3 — Long Puzzle Re-enactment + Structural Mutation Chamber**: `ParityReenactmentScenario` (`NP-04` / `NP-18`, 12–18 kg counterweight, 17s relay window, live bulkhead shift; `R` to execute, `F5` to reset).
- **Zone 4 — Rain World Ecology Terrarium**: `EcologyWorldState` + `PaperMoth`, `PipeCrawler`, `LanternSlug` (`7` sound impulse, `8` beacon light toggle, `9` drop paper bait).
- **Zone 5 — Wabi-Sabi Dream-City Terrace**: `DreamCityAtmosphere` + `WabiSabiMaterial.gdshader` samples (`1` `DuskRainMist`, `2` `MorningSteamHaze`, `3` `LanternNightInk`).

## Headless Verification

```bash
export DOTNET_ROOT="$HOME/.dotnet" && export PATH="$DOTNET_ROOT:$PATH"
/home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux_x86_64 \
  --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/gameplay/wave4_showcase_test.gd -- --no-mouse-capture --no-rule-save
```
