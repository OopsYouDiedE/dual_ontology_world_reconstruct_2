# framework/rendering/wabi_sabi/

Wabi-Sabi (侘寂) Dream-City atmospheric presets and procedural surface shader for *East of Babel* (`《东方梦华录》`), built cleanly on top of the project's existing `SoftToonLight.gdshaderinc`, `WhiteboxStyle.tres` (AgX), and `CoolDarkroomVisuals.gd` Ligne Claire pipeline.

## Files

- `WabiSabiPreset.gd` — `@tool` Resource holding sky/ambient, key/fill light, exponential + height + volumetric fog, AgX grading, Ligne Claire ink overrides, and Sabi patina defaults.
- `WabiSabiMaterial.gdshader` — Spatial shader including `res://framework/rendering/surfaces/SoftToonLight.gdshaderinc`. Implements world-Y rising damp & mortar moss, vertical rain streaks, aged lime-plaster micro-variation & peeled islands, verdigris patina, and an ink-friendly shadow floor (`look_ambient_floor` / `look_shadow_tint`). Works on whitebox/greybox geometry without bespoke UV grunge maps.
- `DreamCityAtmosphere.gd` — Static controller applying any `WabiSabiPreset` to a `Viewport` + `WorldEnvironment` + standard key `DirectionalLight3D`. Always duplicates `Environment` and `Sky` so `WhiteboxStyle.tres` / `Daylight.tres` remain immutable, and automatically disables GPU-only features (`volumetric_fog_enabled`, `ssao_enabled`, `glow_enabled`) when `AcademyStage.is_render_lite()` is `true` or under GL Compatibility.
- `presets/DuskRainMist.tres` — Slate-indigo dusk fog, low grazing amber key, damp rain-streak patina.
- `presets/MorningSteamHaze.tres` — Pale ivory/celadon morning mist, soft amber sun, crisp architectural ink.
- `presets/LanternNightInk.tres` — Deep Prussian darkroom shadows with non-black silver-indigo edge clarity and high-contrast warm lantern pools.

## Quick Usage

```gdscript
const Atmosphere := preload("res://framework/rendering/wabi_sabi/DreamCityAtmosphere.gd")

var preset := Atmosphere.load_preset(Atmosphere.PRESET_DUSK_RAIN_MIST)
Atmosphere.apply_preset(get_viewport(), $WorldEnvironment, preset, self)

var wall_mat := Atmosphere.make_surface_material(preset)
$WallMesh.material_override = wall_mat
```

## Verification

```bash
godot --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/framework/wabi_sabi_rendering_test.gd -- --no-mouse-capture --no-rule-save
```
