# Scholar player skin

The controller loads its original skeleton and animation library, then attaches the four meshes from ScholarRig.glb to that same Skeleton3D by bone name. Keep named skin binds enabled when reimporting. The source mannequin remains in the original animation file as a fallback if a mesh or bind is missing.

During exploration press **O** to cycle layers. In the inspector set ShoulderPlayer3D.outfit to 0 (bare upper body with trousers, belt and shoes), 1 (light teal right-fastening shirt, default), or 2 (dark stand-collar jacket). The shared mesh holds the face, hair, glasses, hands, trousers and footwear. Switching layers does not restart the action or change the collider.

The GLB contains a rest rig and mesh data only. The game supplies 31 controller clips and the existing procedural pose drivers. Clothing uses four-weight linear skinning. The elbows, coat tails, hands and trouser cuffs can still compress or intersect during deep bends. No runtime cloth simulation, new animation clips, or temperature mechanics are included.

## Regression

Run from the game repository with Godot 4.8 after import.

```text
godot --headless --path . -s res://tests/gameplay/scholar_rig_test.gd -- --no-mouse-capture
```

The test instantiates the player, checks the live skeleton and visible layers, then samples the three outfits at five timestamps per clip. It checks transform validity, not collision freedom.

## Attribution and modifications

The character uses the SOMA-X mid body from NVIDIA, adapted locally for the scholar. The identity, facial shape, mesh visibility, proportions, materials and skin weights were modified for this project. Clothing, accessories, hair and footwear are project-specific geometry. The rest skeleton follows the existing project controller.

SOMA-X, Copyright (c) 2026 NVIDIA CORPORATION & AFFILIATES. All rights reserved.

Anny, Copyright (C) 2025 NAVER Corporation. All Rights Reserved.

See the accompanying [Apache License 2.0](LICENSE.txt).
