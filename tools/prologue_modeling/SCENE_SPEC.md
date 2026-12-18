# Prologue Imperial Tower — Authoritative V2.1 Chongqing 10-Segment Historical Prototype Specification (`SCENE_SPEC.md`)

> **Authoritative Source**: Synced to `SCENE_SPEC_CHONGQING_HISTORICAL.md` (V2.1) and verified against `tools/prologue_modeling/validate_prologue_assets.py --strict` (`17/17 GLB PASS`, `7/7 WAV PASS`, `20.678 MB / 24.0 MB`).
> **Visual Direction**: 1900s East Asian Treaty-Port × Chongqing/Hong Kong 3D Folded Vertical City (Ligne Claire + retro gouache cel-shading, 1890–1920 historical prototypes).

## 1. Environment, Export & Coordinate Contract
- **Repo root**: `/home/spark/dual_ontology_world_reconstruct_2` (branch `feat/prologue-chongqing-historical-v2`)
- **Blender CLI**: `/home/spark/tools/blender --background --python <script.py>`
- **Godot 4.8 CLI**: `DOTNET_ROOT="$HOME/.dotnet" PATH="$HOME/.dotnet:$PATH" /home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux_x86_64`
- **Asset Validator**: `python3 tools/prologue_modeling/validate_prologue_assets.py [--strict] [--json]`
- **Output Directories**: `assets/architecture/prologue/` (17 `.glb` kits) and `assets/audio/prologue/` (7 `.wav` assets)
- **Blender → Godot Coordinate Mapping (`export_yup=True`)**:
  - Godot uses `+X` Right, `+Y` Up, `-Z` Forward; Blender `(X, Y, Z)` exports to Godot `(X, Z, -Y)`.
  - Local ground origin at Blender `Z = 0` (Godot `Y = 0`), with foundation skirts extending below `Y = 0` (`-0.6m` to `-14.0m` / `-34.0m` for bridge piers) so terraced slopes have zero floating gaps.
- **glTF 2.0 Export & Budget Rules**:
  - `bpy.ops.export_scene.gltf(filepath=..., export_format='GLB', export_yup=True, export_apply=True, export_normals=True, export_materials='EXPORT')`
  - Single `.glb` strictly **`< 2.0 MB`** (`2,097,152` bytes); combined 17-kit budget **`≤ 24.0 MB`** (verified **`20.678 MB`**); `≤ 12` PBR materials per kit; zero inverted/degenerate normals; valid UVs; applied scale `(1,1,1)`.
  - Architectural kits require smooth `-colonly` collision meshes for Godot 4.8.

## 2. Master Ligne Claire / Retro-Gouache Palette
- **Tatsuno Crimson Brick**: `#8C3B2B` / `#944232` (recessed dark brick `#682B1E`)
- **Pale Granite / Tatsuno White Stone Banding**: `#CFC6B4` (aged sandstone `#B8AFA2`, ashlar `#7A756C`, dark plinth `#524E48`)
- **Aged Plaster (Shikkui)**: `#DFD5C3` / `#C7BEB0`
- **Dark Timber (Chongqing Chuandou / Eaves)**: `#4A2E1E` (beam `#6B442A`)
- **Small Grey-Blue Roof Tiles (小青瓦)**: `#33414D`
- **Oxidized Verdigris / Copper-Teal Roof**: `#2E6E65` / `#45736B` (standing-seam dark trim `#214F49`)
- **Wrought Iron / Riveted Steel**: `#2B2E33` (metallic `0.72`, roughness `0.40`)
- **Brass / Gold Trim**: `#C8A055` (metallic `0.82`, roughness `0.30`)
- **Warm Lantern / Window Emissive Glow**: `#FFDA93` (emission strength `2.0–3.5`)
- **Ficus Canopy Foliage (黄葛树/小叶榕)**: sunlit `#4E6B47`, shaded `#2F4532`
- **Airship Envelope**: ivory linen `#EFE7D4`, vermilion band `#B54334`, midnight gondola `#1E2736`

## 3. Chongqing 10-Segment 3D Folded World Layout (`T0–T4`, `+21.2m` Vertical Gain)
Five vertical terraces: `T0 (0.0–3.0m)` → `T1 (3.0–7.2m)` → `T2 (7.2–12.0m)` → `T3 (12.0–16.8m)` → `T4 (16.8–21.2m)`, with **2 vertical overpass crossings** (S3 over S1 with `≥ 5.33m` clearance; S6 over S5 with `≥ 4.03m` clearance, `Y_min = 16.03m`, `0` S5 overlap tris).
Mainline distance: **`387.5m` (`209.5s` @ `1.85 m/s`)** (walkthrough sweep verified `10/10` segments); with exploration pockets: **`405–425m` (`3.65–4.2 min`)**.

| Seg | Zone & Chongqing Prototype | Start → End (Godot `X, Y, Z` m) | Length | Walk (@1.85m/s) | Key Vertical & Camera Beats |
| :---: | :--- | :--- | :---: | :---: | :--- |
| **S1** | Mist Alley & Que'er Ledge (十八梯 + 石板街) | `(0,0,-2) → (0,3.0,-26)` | `24.2m` | `13.1s` | Rear `Z>0` sealed by `BackAlleyBaokan`; S3 crosses overhead at `Z=-8`; **first upward gaze (`26.6°` pitch LOS beneath S3) launches airship at `P0 (-2.5, 21.5, -42.0)`** |
| **S2** | Tea-House Arcade Switchback (山城暗梯折返) | `(0,3,-26) → (-14,3.6,-26) → (-14,6.6,-8)` | `32.2m` | `17.4s` | Climbs south along west `TimberInn` galleries to `T1` crest |
| **S3** | Flying-Eaves Overpass Bridge (风雨廊桥 + 钢桥) | `(-14,6.6,-8) → (+16,7.2,-8)` | `30.0m` | `16.2s` | **Vertical Crossing #1**: crosses `X=0, Z=-8` at `Y=6.88m` (`5.57m` over S1); open mid-span for airship flyover |
| **S4** | Cliffside Stilted Boardwalk (洪崖洞 + 第三步道) | `(+16,7.2,-8) → (+16,12.0,-44)` | `36.3m` | `19.6s` | 32 steps (`+4.8m`) with 2 west overlooks & `8–12m` stilt columns down into mist valley; enters S5 via open south portal (`X∈[16.0, 18.25]`, `3.80m` headroom) |
| **S5** | Kuixing Hall & Dual-Ground Plaza (魁星楼) | `(+16,12,-44) → (+36,12,-44) → (+36,12,-24)` | `40.0m` | `21.6s` | Through-building brick arch hall with skylight monitor opens onto dual-ground cliff plaza with lower gabled roof nested below railing |
| **S6** | Cliff Steps & Baixiang Skybridge (白象居连廊) | `(+36,12,-22) → (+54,16.8,-22) → (+54,16.8,-56)` | `52.6m` | `28.4s` | **Vertical Crossing #2**: Leg 1 centerline aligned to `(36.0, 12.0, -22.0) → (54.0, 16.8, -22.0)` (`0` S5 overlap tris, `Y_min = 16.03m`), climbing `+4.8m` into riveted steel skybridge |
| **S7** | Ramp & Corner Tea Plaza (口岸拱门转场) | `(+54,16.8,-56) → (+82,17.4,-56) → (+82,18.0,-36)` | `48.0m` | `25.9s` | Corner tea terrace leads through `ArchwayGate` (`4m×4m` stone arch) onto Imperial Avenue |
| **S8** | Upper Imperial Avenue & Press Pavilion | `(+82,18,-36) → (+120,18,-36)` | `38.0m` (`46m`) | `20.5–24.9s` | 5 treaty-port arcade shops, *Ficus virens* tree grates, north pocket `PressPavilion` at `Z=-44` |
| **S9** | Mist-Sea Ceremonial Viaduct (兰德瓦瑟 + 万世桥) | `(+120,18,-36) → (+172,20,-36)` | `52.0m` | `28.1s` | Stone viaduct piers descend to `Y=-14m` (`32–34m` tall) facing Imperial Tower |
| **S10** | Tower Forecourt & Imperial Tower | `(+172,20,-36) → (+204,21.2,-36)`, center `(232,21.2,-36)` | `32.0m` | `17.3s` | `100m` tower (`Y=+121.2m` spire) with `Z=90–100m` mooring mast for airship orbit |

## 4. Authoritative 17-GLB Manifest (`assets/architecture/prologue/`)
Combined 17-kit verified size: **`20.678 MB / 24.0 MB`** (every single `.glb` `< 2.0 MB`, `17/17 PASS`, `≤ 12` materials each).

### Live Scene Draw-Call & Context Building Budget (`PrologueChongqingManifest.gd`)
- **Consolidated Context Buildings**: **`6` hero hillside buildings** (`3 × TimberInn` + `3 × RedBrickTeal` = **`69` draw calls**):
  - `TimberInn_S1_West (-8.4, 0.0, -1.5)`, `TimberInn_S2_WestTerrace (-21.5, 4.8, -17.5)`, `TimberInn_S7_NorthHill (68.0, 17.2, -65.5)`
  - `RedBrickTeal_S1_East (8.4, 0.0, -17.5)`, `RedBrickTeal_S2_NorthHill (-8.0, 3.6, -35.5)`, `RedBrickTeal_S5_NorthBackdrop (26.0, 12.0, -53.5)`
  - S1 flanks are held strictly at `|X| >= 8.2m` so the S1 spawn → `P0` airship sky sightline stays unobstructed.
- **Architecture Draw-Call Rollup**: `primary_kits=151` + `context_buildings=69` (`3 × TimberInn` `33 DC` + `3 × RedBrickTeal` `36 DC`) + `multimesh_props=20` (`UrbanBotanicalPropsKit.glb`, down from `42 DC`) + `airship=18` (`WingedAirship_Hero` `17 DC` + `MemoryFade_WingedAirship_Distant` collapsed proxy `1 DC`, down from `17 DC`) = **`258 / 260` architecture DC**.
- **Full Live Scene Draw-Call Rollup**: **`285` DC** (`258` architecture + `S10_CeremonialForecourt` material-batched `4 DC` [down from `22 DC`] + `Characters` `16 DC` + `MistLayers` `3 DC` + `MemoryFadeBoundary` `4 DC`).

| # | Kit File (`.glb`) | Generator (`tools/prologue_modeling/`) | Category | Placement / Anchor (Godot) | Historical Prototype | `-colonly` | Verified Size |
| :---: | :--- | :--- | :--- | :--- | :--- | :---: | :---: |
| 1 | `BackAlleyBaokan.glb` | `build_back_alley_baokan.py` | New Chongqing | `(0.0, 0.0, +0.5)` facing `-Z` | Shibati stone retaining wall, locked iron spear gate, overhead arcade belly | Req (1) | `1.124 MB` |
| 2 | `S2SwitchbackStairs.glb` | `build_s2_switchback.py` | New Chongqing | S2 `(-14..0, 3.0..6.6, -26..-8)` | Chongqing covered switchback alley stairs, landings & iron handrails | Req (2) | `1.499 MB` |
| 3 | `OverpassBridge.glb` | `build_overpass_bridge.py` | New Chongqing | Center `(+1.0, 6.9, -8.0)`, `X=-14..+16` | Sichuan flying-eaves covered bridge × 1900 riveted steel footbridge (`≤0.52m` deck depth) | Req (4) | `1.277 MB` |
| 4 | `CliffBoardwalk.glb` | `build_cliff_boardwalk.py` | New Chongqing | `(+16.0, 7.2, -8.0)` → `(+16.0, 12.0, -44.0)` | Hongyadong cliffside stilted timber boardwalk & overlooks | Req (3) | `1.707 MB` |
| 5 | `KuixingPlaza.glb` | `build_kuixing_plaza.py` | New Chongqing | `(+16.0, 12.0, -44.0)` → `(+36.0, 12.0, -24.0)` | Kuixinglou dual-ground cliff plaza, skylight brick-arch hall & nested tile-roof house | Req (4) | `1.582 MB` |
| 6 | `BaixiangSkybridge.glb` | `build_baixiang_skybridge.py` | New Chongqing | Leg 1 `(+36.0, 12.0, -22.0)` → `(+54.0, 16.8, -22.0)` → `(+54.0, 16.8, -56.0)` | Baixiangju cliff stair + 8-bay riveted steel truss skybridge & mid-tower (`Y_min=16.03m`, `0` S5 overlap) | Req (3) | `1.783 MB` |
| 7 | `S7CornerTeaPlaza.glb` | `build_s7_tea_plaza.py` | New Chongqing | S7 `(+54..+82, 16.8..18.0, -56..-36)` | Sloped ramp & treaty-port corner tea canopy plaza before S8 gate | Req (6) | `1.114 MB` |
| 8 | `SteppedAlleyKit.glb` | `build_stepped_alley.py` | Upgraded Hist. | `(0.0, 0.0, -2.0)` along `-Z` to `-26.0` | Pottinger St. granite steps (`150×360mm`), side drains, Que'er window ledge | Req (3) | `0.939 MB` |
| 9 | `TimberInn.glb` | `build_timber_inn.py` | Upgraded Hist. | 3 hero hillside placements (S1/S2/S7) | East Sichuan chuandou stilted timber inn & Cantonese tea-house arcade | Req (1) | `1.339 MB` |
| 10 | `RedBrickTeal.glb` | `build_redbrick_teal.py` | Upgraded Hist. | 3 hero hillside placements (S1/S2/S5) | Tatsuno red-brick/white-granite banding, `-3.2m` plinth, 2F Corinthian colonnade, verdigris mansard & cresting | Req (1) | `1.513 MB` |
| 11 | `ArchwayGate.glb` | `build_archway_gate.py` | Upgraded Hist. | S7→S8 `(+82.0, 18.0, -44.0)` turning `+X` | Lingnan/Chongqing stone voussoir gate (`4.0×4.0m` clear, `f/L=0.35`, open iron gates) | Req (1) | `0.522 MB` |
| 12 | `ImperialAvenueKit.glb` | `build_imperial_avenue.py` | Upgraded Hist. | `(+82.0, 18.0, -36.0)` → `(+120.0, 18.0, -36.0)` | Victorian crowned granite avenue, 5 bespoke 1900 arcade shopfronts, street props | Req (2) | `1.740 MB` |
| 13 | `PressPavilion.glb` | `build_press_pavilion.py` | Upgraded Hist. | S8 north pocket `(+101.0, 18.0, -44.0)` | Belle Époque iron-and-glass news pavilion, flip timetable, Emeralite & Morse telegraph | Req (1) | `0.591 MB` |
| 14 | `CeremonialBridge.glb` | `build_ceremonial_bridge.py` | Upgraded Hist. | `(+120.0, 18.0, -36.0)` → `(+172.0, 20.0, -36.0)` | Landwasser/Manseibashi masonry viaduct, spandrel relief arches, deep mist piers | Req (2) | `1.055 MB` |
| 15 | `ImperialTower.glb` | `build_imperial_tower.py` | Upgraded Hist. | Tower center `(232.0, 21.2, -36.0)` | Chicago riveted steel + Tatsuno brick + Teikan roof + `16:30` clock + Zeppelin mooring mast | Req (2) | `0.915 MB` |
| 16 | `WingedAirship.glb` | `build_winged_airship.py` | Upgraded Hist. | Hover `P0 (-2.5, 21.5, -42.0)` → `Curve3D` | Zeppelin LZ 1 rigid hull + Lebaudy keel + 1900 ribbed canvas biplane wings & outrigger props | Opt | `0.866 MB` |
| 17 | `UrbanBotanicalPropsKit.glb` | `build_urban_microprops.py` | Botanical/Props | Instanced across S1–S8 (`20 DC`, `8` mats, `0` audit warnings) | *Ficus virens* / *F. microcarpa* with aerial roots & Victorian cast-iron tree grates, telegraph poles, micro-props | Opt | `1.095 MB` |

## 5. 3D-SDF Memory Fade Uniform Contract (`levels/prologue_imperial_tower/MemoryFadeBoundary.gdshader`)
Replaces legacy 2D XZ fade with an **anisotropic 3D polyline SDF** so vertically stacked decks (S3 over S1, S6 over S5) and deep cliff stilts/piers remain legible down into the mist valley:

$$d_{\text{fade}}(p) = \min_{i \in [0..9]} \sqrt{\Delta x_i^2 + \Delta z_i^2 + (\texttt{aniso\_y\_weight} \cdot \Delta y_i)^2}$$

- **Core SDF Uniforms**:
  - `uniform vec3 spine_pts[11]` — 11 world-space 3D polyline vertices spanning S1 start through S10 forecourt.
  - `uniform float seg_radii[10]` — per-segment clear-corridor radii (`[12.0, 14.5, 9.5, 11.0, 17.5, 18.5, 19.0, 16.0, 16.5, 29.0]`).
  - `uniform float aniso_y_weight = 0.45` (range `0.1–1.0`) — vertical distance compression preserving `15–25m` deep stilts and `32m` viaduct piers.
  - `uniform float fade_band_width = 14.0` (range `2.0–40.0`) — newsprint-ink sketch transition width.
  - `uniform float fog_band_width = 34.0` (range `6.0–80.0`) — outer mist dissolve width.
- **Surface & Sketch Uniforms**: `albedo_color`, `base_texture`, `base_roughness (0.88)`, `base_metallic (0.0)`, `paper_color`, `ink_color`, `mist_color`, `ink_line_density (3.0)`, `ink_strength (0.90)`, `paper_grain_strength (0.14)`, `mist_strength (0.76)`, `paper_unlit_lift (0.44)`.
- **Runtime Binding Coverage**: **`7/7`** shader-bound `MemoryFade_*` meshes across the **`9`** logical boundary zones (`MemoryFade_WingedAirship_Distant` collapsed to a single-surface **`1 DC`** proxy, down from `17 DC`, plus flanking `MemoryFadeBoundary` silhouettes and avenue fade zones).

## 6. Steam Airship First-Gaze Trigger & Unidirectional Spline Contract
- **No Reverse Oscillation**: Legacy `sin(t * 0.35) * drift_amp` backward oscillation is permanently removed; forward `progress += speed * delta` is strictly monotonic.
- **Unoccluded S1 Sightline (`26.6°` Pitch LOS)**: `P0` is anchored at **`(-2.5, 21.5, -42.0)`** so a player standing at S1 start `(0, 1.65, -2.5)` has a clean, unoccluded **`26.6°`** upward pitch sightline passing cleanly beneath `OverpassBridge` (`Z = -8.0, Y = 6.88m`).
- **4-State Machine**:
  1. `IDLE_HOVER`: Subtle vertical breathing hover at **`P0 (-2.5, 21.5, -42.0)`**, zero backward drift.
  2. `LAUNCH_ACCEL`: Triggered once on first upward gaze; plays `airship_whistle_trigger.wav` and accelerates `0 → 9.5 m/s` over `3.0s` (cubic ease).
  3. `CRUISE_SPLINE`: Monotonic cruise along 8-waypoint `Curve3D` at **`8.5–10.5 m/s`** with tangent heading + `±6°` roll banking.
  4. `TOWER_ORBIT`: Seamless clockwise orbit around Imperial Tower mooring mast `(232.0, 114.0, -36.0)` at `R = 44.0m`, speed **`7.5 m/s`**.
- **5-Condition First-Gaze Trigger (`@export var require_first_gaze: bool = true`)**:
  1. State is `IDLE_HOVER` and `_airship_triggered == false`.
  2. Player camera pitch `cam_pitch_deg >= 14.0°`.
  3. Angle between camera forward and airship center `<= 25.0°`.
  4. Airship anchor inside view frustum with unobstructed sightline (ignoring transparent mist/distant railings).
  5. Continuous gaze dwell `_gaze_dwell >= 0.16s`.
- **8-Waypoint `HERO_SPLINE_POINTS` (Godot `X, Y, Z`)**:
  - **`P0 (-2.5, 21.5, -42.0)`** (S1 spawn hover, `26.6°` pitch LOS beneath S3) → `P1 (+4.0, 35.0, -14.0)` (S1/S3 overpass low flyover) → `P2 (+28.0, 42.0, -12.0)` (S4 cliff climb) → `P3 (+48.0, 54.0, -38.0)` (S5/S6 skybridge east-window pass) → `P4 (+86.0, 68.0, -52.0)` (S8 avenue cruise) → `P5 (+138.0, 86.0, -24.0)` (S9 viaduct ascent) → `P6 (+188.0, 108.0, -36.0)` (Tower west entry tangent) → `P7` (clockwise `TOWER_ORBIT`).

## 7. 7-WAV Deterministic Audio Contract (`assets/audio/prologue/`)
Generated offline via `python3 tools/prologue_audio/generate_prologue_audio.py` (pure Python `numpy`/`scipy`/`wave`, deterministic seed `1900`, `< 10s` runtime, `44100 Hz / 16-bit PCM`, TPDF dither, loop seam delta `< 0.01`).
- **Master Headroom Contract**:
  - **3 Stereo BGM Loops**: `-5.16 dBFS` peak ceiling (`1,628,308` samples = `36.9231s`, phase-locked D-major pentatonic `78 BPM 3/4`).
  - **4 Mono 3D Airship SFX Layers**: `-3.66 dBFS` (whistle) / `-4.66 dBFS` (boiler, propeller, rigging loops), maintaining **`2.16 dB`** combined runtime headroom at the 20m airship flyover peak.

| # | WAV File | Bus / Mode | Ch | Exact Samples | Duration | Mastered Peak | Synthesis & Runtime Routing |
| :---: | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| 1 | `prologue_bgm_alley_loop.wav` | `Music` / Sync Loop | 2 (Stereo) | `1,628,308` | `36.9231s` | `-5.16 dBFS` | S1–S4: 78 BPM 3/4 D-major pentatonic brass music-box, guzheng/harp arpeggio, cello drone, mist pink-noise bed |
| 2 | `prologue_bgm_skybridge_loop.wav` | `Music` / Sync Loop | 2 (Stereo) | `1,628,308` | `36.9231s` | `-5.16 dBFS` | S5–S8: Phase-locked detuned strings, French horn swells, double-bass/timpani 3/4 pulse, celesta ostinato |
| 3 | `prologue_bgm_bridge_tower_loop.wav` | `Music` / Sync Loop | 2 (Stereo) | `1,628,308` | `36.9231s` | `-5.16 dBFS` | S9–S10: Phase-locked solemn brass fanfare, 16'/8'/4' pipe organ pedal, bronze bell modal partials, strings & bass drum |
| 4 | `airship_whistle_trigger.wav` | `Sfx` / 3D One-Shot | 1 (Mono) | `167,580` | `3.8000s` | `-3.66 dBFS` | Dual-chime `293.66/440.38 Hz` (`-35c` scoop, `-45c` sag) + dual-BPF steam hiss; `unit_size=42, max_dist=320` |
| 5 | `airship_boiler_chug_loop.wav` | `Sfx` / 3D Loop | 1 (Mono) | `264,600` | `6.0000s` | `-4.66 dBFS` | `2.0 Hz` twin-cylinder chug (12 cycles), `42/63 Hz` firebox rumble, `1.5s/4.5s` `3800 Hz` relief-valve hiss; `unit_size=22, max_dist=180` |
| 6 | `airship_propeller_thump_loop.wav` | `Sfx` / 3D Loop | 1 (Mono) | `441,000` | `10.0000s` | `-4.66 dBFS` | Twin 4-blade props `14.5 Hz` (145 cyc) & `15.1 Hz` (151 cyc) = 6 phasing beats + vortex noise; `unit_size=28, max_dist=220` |
| 7 | `airship_rigging_wind_loop.wav` | `Sfx` / 3D Loop | 1 (Mono) | `352,800` | `8.0000s` | `-4.66 dBFS` | 4 high-Q D-pentatonic Aeolian modes (`370/587/880/1319 Hz`), `48 Hz` hull flutter, airflow; `unit_size=18, max_dist=140` |

## 8. V2.1 Visual Polish & Walkthrough Hardening Changelog
- **10-Pass Visual & Material Polish**:
  1. **Material Consolidation & Draw-Call Batching**: Unified all 17 GLBs to `≤ 12` shared Ligne Claire retro-gouache materials and batched static visuals (e.g., `BackAlleyBaokan` `23 → 12` mats; `S2SwitchbackStairs` `57 → 12` draw calls).
  2. **KuixingPlaza Architectural Upgrade**: Added raised clerestory skylight monitor, standing-seam `TealCopper` roof ribs, and stepped parapet coping on Leg 1 hall; added 4-pane `WroughtIron` cross-mullions and stone sills across all 4-story red-brick facades; upgraded the nested lower gabled house with dressed stone plinth, casement mullions, hinged teal shutters, overhanging timber rafters, and corrugated `小青瓦` clay tile ribs.
  3. **S8 Treaty-Port Avenue & Press Pavilion**: Upgraded `ImperialAvenueKit` to a 38m crowned granite boulevard with single-track tramway grooves, 5 bespoke 1900 arcade shopfronts, and north-side `PressPavilion` pocket.
  4. **Historical Botanical & Micro-Props Kit**: Built `UrbanBotanicalPropsKit` with gnarled *Ficus virens* (`黄葛树`) buttress/aerial roots, Victorian cast-iron tree grates, telegraph poles, and period street micro-props (zero primitive spheres/lollipop foliage).
  5. **Round 12–14 Draw-Call Consolidation**: Pruned hillside context buildings to 6 hero placements (`69 DC`), reduced `UrbanBotanicalPropsKit.glb` to **`20 DC`** (`8` materials, `1.095 MB`, `0` warnings in `audit_glb_geometry_deep.py`), material-batched `S10_CeremonialForecourt` to **`4 DC`** (down from `22 DC`), and collapsed `MemoryFade_WingedAirship_Distant` to a single-surface **`1 DC`** proxy (down from `17 DC`). Result: **`258 / 260` architecture DC** (`285` full live scene DC).
  6. **Airship P0 Sightline Calibration**: Repositioned airship hover anchor to `P0 (-2.5, 21.5, -42.0)` for an unobstructed `26.6°` pitch LOS beneath `OverpassBridge` from S1 spawn `(0, 1.65, -2.5)`.
  7. **Audio Mastering Headroom Pass**: Re-mastered all 3 stereo BGM loops to `-5.16 dBFS` and 4 mono 3D airship SFX layers to `-3.66 / -4.66 dBFS`, guaranteeing `2.16 dB` runtime headroom at the 20m flyover peak.
  8. **3D-SDF Memory Fade Upgrade**: Upgraded `MemoryFadeBoundary.gdshader` to the 10-segment anisotropic 3D polyline SDF (`aniso_y_weight = 0.45`) preserving vertical overpasses and deep valley piers.
  9. **Companion Narrative Schedule**: Modularized 10-segment Que'er waypoints and story beats in `PrologueQueerBeats.gd` (`19` waypoints, `10` segment beats + `airship_first_lookup`).
  10. **4-View & Full-City Visual Render Audits**: Verified individual kit contact sheets (`render_audit_chongqing.py`) and full-city establishing overview (`render_chongqing_overview.py`, `1280×1280` Cycles CPU AgX).
- **Cross-Kit Collider Junction Hardening**:
  - **S4 → S5 South Entry Portal (`KuixingPlaza.glb`)**: Opened `Col_HallWallsCeiling-colonly` across `X ∈ [16.0, 18.25], Z ∈ [-41.30, -40.70]` with `3.80m` headroom (`Y = 15.80m >= 14.6m`, `0` blocking tris) and bridged `Col_Floor-colonly` across `Z ∈ [-41.30, -39.50]` to eliminate the `Z = -40.55` knee/head snag.
  - **S5 → S6 Clearance Lock (`BaixiangSkybridge.glb`)**: Aligned Leg 1 centerline to `(36.0, 12.0, -22.0) → (54.0, 16.8, -22.0)` with `0` S5 overlap triangles and `Y_min = 16.03m` (`≥ 4.03m` vertical clearance over S5 Leg 2).
  - **Smooth Walkability Across All 10 Segments**: Maintained smooth sloped `-colonly` ramps/floor slabs and intact boundary colliders across `S1–S10` (`4` `-colonly` colliders in `KuixingPlaza`, `3` in `BaixiangSkybridge`, `2` in `S2SwitchbackStairs`, `4` in `OverpassBridge`, `3` in `CliffBoardwalk`).

## 9. Headless Test Suite Inventory (`tests/prologue/`, Godot 4.8)
All 5 permanent headless verification suites run via Godot 4.8 Mono (`--headless --script tests/prologue/<script>.gd`):

| # | Test Script | Verified Result | Coverage |
| :---: | :--- | :--- | :--- |
| 1 | `test_prologue_chongqing_walkthrough.gd` | `10/10` segments (`387.5m`) | `0` holes, `0` knee/head snags, `0` step errors across `S1..S10` + key clearances |
| 2 | `test_prologue_audio_and_flight.gd` | `67 passed, 0 failed, 0 warnings` | Airship 4-state FSM, monotonic spline, first-gaze trigger, 3-stem BGM & 4-layer 3D SFX |
| 3 | `test_prologue_chongqing_props.gd` | `9 passed, 0 failed` | `106` MultiMesh prop instances, `0` encroachments, `0` floating props |
| 4 | `test_prologue_queer_beats.gd` | `41 passed, 0 failed, 0 warnings` | `19` spine waypoints, `10` segment dialogue beats + `airship_first_lookup` |
| 5 | `test_prologue_chongqing_budgets.gd` | Active CI gate | Live draw calls (`258/260` arch, `285` full), lighting (`8` OmniLights, `0` shadows), audio buses, `MemoryFade` (`7/7` meshes / `9` zones), airship hover |
