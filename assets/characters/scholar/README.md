# Player wardrobe

Set `ShoulderPlayer3D.hero_id` before the node enters the scene. The default `whitebox` and `detective` both load [DetectiveRig.glb](DetectiveRig.glb). The other choices are [hale](HaleRig.glb), [quer](QuerRig.glb) and [lucian](LucianRig.glb). They use the 52 named binds, 31 clips, collision shape and interaction sockets of the [controller](../animations/whitebox_controller_anims.glb). Export normalizes their design heights to the same 1760 mm reference. The original mannequin remains a fallback in the animation source.

Press **O** to cycle `outfit` through training (0), inner layers (1) and the full look (2, default). The detective wears a tailcoat and Quer a six-gore skirt. The common mesh stays visible. All four skins retain the detective mesh names and `scholar_layers` metadata for compatibility.

[GarmentMotion](../../../gameplay/crossing/GarmentMotion.gd) drives five damped responses from hip movement. Both shading passes use [ClothMotion](../../../framework/rendering/actors/ClothMotion.gdshaderinc) and the same UV2 weights. Knee positions guide the long hems. Hands follow the wrists. Layers can intersect in motion. The solver approximates fabric response and does not resolve cloth collisions.

See the [game preview](../../../docs/design/character_fit/evidence/garment-motion.mp4), [pattern review](../../../docs/design/character_fit/cuts.html) and [export instructions](../../../tools/character_fit/README.md).

## Regression

Run after importing with Godot 4.8.

```text
godot --headless --path . -s res://tests/gameplay/scholar_rig_test.gd -- --no-mouse-capture
godot --headless --path . -s res://tests/gameplay/wardrobe_motion_test.gd -- --no-mouse-capture
```

## Attribution and modifications

The cast uses the SOMA-X mid body from NVIDIA, adapted locally for four characters. The identity, facial shape, mesh visibility, proportions, materials and skin weights were modified for this project. Clothing, accessories, hair and footwear are project-specific geometry. The rest skeleton follows the existing project controller.

SOMA-X, Copyright (c) 2026 NVIDIA CORPORATION & AFFILIATES. All rights reserved.

Anny, Copyright (C) 2025 NAVER Corporation. All Rights Reserved.

See the accompanying [Apache License 2.0](LICENSE.txt).
