# assets/characters/animations/

Contains `whitebox_controller_anims.glb` (52-bone rig + locomotion clips).

## Detective

The default player (`whitebox` or `detective`) loads [DetectiveGait.res](DetectiveGait.res) into a per-instance animation library. The shared controller still supplies all 26 contextual clips, including carry and crouch. Other actors retain the original walking and running motions.

[Three-angle preview](../../../docs/design/character_fit/evidence/detective-gait.mp4) · [Source](../../../tools/character_fit/bake_gait.gd)

| Cycle | Reference speed (m/s) | Duration (s) |
| --- | ---: | ---: |
| idle | 0 | 3.80 |
| walk_formal | 1.12 | 1.12 |
| walk | 1.85 | 0.82 |
| run | 2.50 | 0.74 |
| sprint | 3.40 | 0.66 |

Positive Z is forward in the source skeleton. Heel contacts are phased at 0 and 0.5 for the left and right feet. The tree normalizes each moving cycle to one second, blends its stride distance and feeds measured speed divided by stride distance to TimeScale. The pose driver uses that same phase for footsteps. Runtime IK remains responsible for uneven floors.

Run from the project root. The bake uses the existing rig and generated joint curves without external motion data.

```text
godot --headless --path . -s res://tools/character_fit/bake_gait.gd -- --no-mouse-capture
godot --headless --path . -s res://tests/gameplay/detective_gait_test.gd -- --no-mouse-capture
godot --minimized --path . -s res://tools/character_fit/gait_proof.gd -- --no-mouse-capture --movie
ffmpeg -y -framerate 30 -i artifacts/figure_fit/gait/%04d.png -frames:v 285 -an -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart docs/design/character_fit/evidence/detective-gait.mp4
```
