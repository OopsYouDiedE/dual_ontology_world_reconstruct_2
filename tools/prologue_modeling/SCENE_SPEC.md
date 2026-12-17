# Prologue Imperial Tower — Master 3D Modeling & Coordinate Contract

- **Repo root**: `/home/spark/dual_ontology_world_reconstruct_2`
- **Blender CLI**: `/home/spark/tools/blender --background --python <script.py>`
- **Godot 4.8 CLI**: `DOTNET_ROOT="$HOME/.dotnet" PATH="$HOME/.dotnet:$PATH" /home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux_x86_64`
- **Output `.glb` directory**: `assets/architecture/prologue/`
- **Export settings (Blender 5.3.0 -> Godot 4.8)**:
  - Use `bpy.ops.export_scene.gltf(filepath=..., export_format='GLB', export_yup=True, export_apply=True, export_normals=True, export_materials='EXPORT')`
  - Every mesh must have outward-facing normals, valid UV map, applied transforms (`scale=(1,1,1)`), clean PBR materials (Base Color, Roughness, Metallic, Emission Strength/Color for lanterns/windows).
  - Keep each `.glb` under **2 MB** (lean, crisp architectural geometry; no subsurf bloat).
  - **Coordinate convention in Blender** (before `export_yup=True` converts Blender `(X, Y, Z)` -> Godot `(X, Z, -Y)`):
    - Model every asset with its local ground base at `Z = 0` (which becomes Godot `Y = 0`), centered cleanly on local `X = 0, Y = 0` (or documented anchor), facing `+Y` (Godot `-Z` forward) unless specified below.

## Master Palette (matching `docs/rendering/stepped_alley/overhead_01.png`, `overhead_08.png`, `duo_key.png`)
- **Ashlar Stone / Parapet**: `#B8AFA2` (warm weathered limestone), mortar/dark stone `#7A7268`
- **Aged Plaster (Shikkui)**: `#DFD5C3` (warm ivory stucco)
- **Dark Timber (Tea-House / Eaves)**: `#4A2E1E` (rich dark cedar), lighter beam `#6B442A`
- **Roof Tiles (Curved Eaves)**: `#33414D` (slate blue-grey ceramic tile)
- **Red Brick (Tatsuno Masonry)**: `#9E4A38` (warm terracotta brick) with `#DDD5C7` white stone band courses
- **Oxidized Teal Copper (Cornice / Dome / Shutters)**: `#4C7A72` (verdigris teal) and trim `#355C56`
- **Brass / Gold Trim**: `#CBA45C` (metallic `0.85`, roughness `0.32`)
- **Wrought Iron / Dark Steel**: `#2B2E33` (metallic `0.75`, roughness `0.45`)
- **Warm Lantern / Window Glow (Emissive)**: `#FFDA93` (emission strength `2.2`–`3.5`)
- **Airship Canvas Envelope**: `#EFE7D4` (ribbed ivory linen), **Vermilion Band**: `#B54334`, **Midnight Nose/Gondola**: `#1E2736`

## 6-Segment World Layout in Godot Coordinates (`+X` Right, `+Y` Up, `-Z` Forward)
1. **Segment 1 — Stepped Alley (`SteppedAlleyKit.glb`)**: runs along `-Z` from `Z = 0` to `Z = -42.0m`, ascending `Y = 0.0m -> +5.4m`:
   - Start Landing: `Z = 0` to `-6m`, `Y = 0.0m`, width `3.8m`
   - Flight 1: `Z = -6` to `-16m`, `Y = 0.0 -> +2.4m` (15 steps, `0.16m` rise x `0.66m` run or 14 steps)
   - Mid Window Landing (Que'er's Ledge): `Z = -16` to `-24m`, `Y = +2.4m`, width `4.2m`; carved stone sill on LEFT (`X = -2.1m`, top at `Y = +3.55m`) with teal shutters & geometric lattice screen
   - Flight 2: `Z = -24` to `-36m`, `Y = +2.4 -> +5.4m` (18 steps)
   - Top Crest Landing: `Z = -36` to `-42m`, `Y = +5.4m`, width `4.0m`
   - Flanking buildings along Segment 1:
     - LEFT (`X < -2.1m`): `TimberInn.glb` (footprint `12m x 8m`, height `14m`, base `Y=0`, tiled eaves, glowing lattice windows, hanging lanterns)
     - RIGHT (`X > +2.1m`): `RedBrickTealBuilding.glb` (footprint `12m x 8m`, height `15m`, base `Y=0`, Tatsuno red brick + white stone stripes + oxidized teal cornice attic)
2. **Segment 2 — Low Brick Arch & 90° Turn (`ArchwayGate.glb`)**:
   - Centered at `Z = -42m`, turns **RIGHT (`+X`)** onto Imperial Avenue!
   - Clear opening: `3.6m` wide x `2.6m` tall arch (`Y = +5.4m` floor), outer mass `8m x 6m x 8m`.
3. **Segment 3 — Imperial Avenue Front (`ImperialAvenueKit.glb`)**:
   - Runs along `+X` from `X = +4m` to `X = +59m` (`55m` long), centered on `Z = -44m`, width `16m` (`Z = -52m` to `-36m`), floor `Y = +5.4m -> +6.0m`.
   - Includes modular avenue pavement, curbs, ornate twin-globe lamps, arcade facades, newsstand & tea/chess micro-pockets (`5m` deep), and low-poly side-street silhouettes for Memory Fade.
4. **Segment 4 — Street-Side Press Pavilion (`PressPavilion.glb`)**:
   - Located at `X = +59m` to `+77m` (`18m` long along `+X`), `Z = -44m` (`12m` wide), floor `Y = +6.0m`.
   - Semi-indoor hall with front (`-X`) and rear (`+X`) arched pass-through doors, arched windows, mahogany reading counters, archive shelves, brass hanging lamps.
5. **Segment 5 — Mist-Sea Ceremonial Bridge (`CeremonialBridge.glb`)**:
   - Runs along `+X` from `X = +77m` to `X = +127m` (`50m` long), centered on `Z = -44m`, width `12m`, rising gently `Y = +6.0m -> +8.0m`.
   - Grand arched stone bridge piers extending down to `Y = -12m` into the mist sea, balustraded railings, lantern obelisks every `10m`.
6. **Segment 6 — Imperial Tower & Forecourt (`ImperialTower.glb`)**:
   - Forecourt: `X = +127m` to `+159m` (`32m x 32m`), `Z = -44m`, `Y = +8.0m`.
   - Monumental Imperial Tower centered at `X = +175m, Z = -44m`, base `Y = +8.0m`, rising to **`Y = +108m` (`100m` tall!)** so it dominates the skyline immediately upon turning the corner at `X = +4m`!
7. **Hero Airborne Landmark — Winged Steam Airship (`WingedAirship.glb`)**:
   - Modeled at `1:1` scale: length **`42m`** (can be scaled `1.0`–`3.0x` in Godot for close flyover or distant horizon), wingspan **`38m`**, centered at origin, nose pointing `+Y` (Godot `-Z`).
