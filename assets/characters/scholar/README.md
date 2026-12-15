# Long-coat detective

[DetectiveRig.glb](DetectiveRig.glb) is the game skin. It replaces the former short jacket. The controller keeps the 52 named binds, 31 animation clips, collision shape and interaction sockets from the [animation source](../animations/whitebox_controller_anims.glb). The source mannequin is hidden and removed at attachment. It remains in that animation source for the controller fallback.

Press **O** to switch outfits without restarting the current animation. The inspector property `ShoulderPlayer3D.outfit` uses 2 for the default long coat, 0 for training clothes, and 1 for shirt and trousers. Keep named skin binds enabled. The legacy metadata key `scholar_layers` is retained for callers.

The four meshes are DetectiveCommon, DetectiveTraining, DetectiveShirt and DetectiveCoat. ProductionCast uses the [detective shader](../../../framework/rendering/actors/Detective.gdshader) with embedded skin, hair and pigment textures. Runtime hands follow the wrist. Coat tails follow the thighs and may compress against the legs in a deep crouch. There is no runtime cloth simulation. The workshop file separately holds the anatomical view, eye study and registered pose keys.

See the [illustrated report](../../../docs/design/character_fit/review.html#game-layers) and [export instructions](../../../tools/character_fit/README.md).

## Regression

Run from the game repository with Godot 4.8 after import.

```text
godot --headless --path . -s res://tests/gameplay/scholar_rig_test.gd -- --no-mouse-capture
```

The test instantiates the player, checks the live skeleton and visible layers, then samples the three outfits at five timestamps per clip. It checks transform validity, not collision freedom.

## Attribution and modifications

The character uses the SOMA-X mid body from NVIDIA, adapted locally for the detective. The identity, facial shape, mesh visibility, proportions, materials and skin weights were modified for this project. Clothing, accessories, hair and footwear are project-specific geometry. The rest skeleton follows the existing project controller.

SOMA-X, Copyright (c) 2026 NVIDIA CORPORATION & AFFILIATES. All rights reserved.

Anny, Copyright (C) 2025 NAVER Corporation. All Rights Reserved.

See the accompanying [Apache License 2.0](LICENSE.txt).
