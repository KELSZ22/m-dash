# M-Dash runner blockout

[Four-view turnaround](turnaround.png) · [Blender source](runner_blockout.blend)

The first review covers the silhouette and proportions. Compare the head and shoulder widths, the shirt hem, the space between the legs, and the volume above the cuffs with the supplied character sheet. In the back view, check whether the hair taper, sando straps and stripes read clearly from the chase camera's direction.

The four orthographic cameras use the same scale, lighting and ground line. Each view is a Cycles render from Blender 5.3.1. The sheet adds a background, alignment lines and labels. Individual renders have transparent backgrounds.

[Front](front.png) · [Side](side.png) · [Back](back.png) · [Three-quarter](three_quarter.png)

## Editing the study

Open the blend and use the Outliner collections for proportions, clothing, hair and temporary face guides. Hide collection 04 to inspect the head planes alone. The swept hair masses, face marks, fists and feet establish size and placement. The clothing colors are provisional. The stripes share the trouser surface. Several forms meet or overlap by design in this unbound study.

The model faces Blender −Y with Z up, soles at 0 m. The highest hair point reaches 1.808 m. The existing body reaches 1.760 m and the standing collider reaches 1.800 m. Preserve the foot plane and check hair clearance in the eventual fit pass. No collider changes were made.

## Rig audit

The editable rig source is `assets/models/characters/main_character_base.blend`. Its single gray Body mesh has 5,942 vertices, 21 vertex groups and an Armature modifier. Body and Athlete have unit scale, zero rotation and zero translation. The rest pose is a wide A-pose. The arms-down study follows the illustrated turnaround and will need to be fitted to that rest pose before skinning.

The armature has 22 bones including the non-deforming Root. Both sides use .L and .R suffixes. The inspected rest axes are bone-specific, with mirrored arm rolls and differing left and right leg rolls. Preserve the local rest matrices when reusing the rig.

- Root → Pelvis → Spine → Chest → Neck → Head
- Chest → Clavicle → UpperArm → Forearm → Hand on each side
- Pelvis → Thigh → Shin → Foot → Toes on each side

There are no finger bones. Independent skeletal finger animation would require a separately approved change. The source contains no animation actions. Godot uses separate libraries.

Before the playable prototype, both runner and catcher instantiated `assets/models/characters/runner_rig.scn` with 180° of Y rotation. A direct replacement would affect both. The runner expects `Visual/Model/AnimationPlayer` and `Visual/Model/Athlete/Skeleton3D/Body`. The current skin has 22 binds. The controller moves the player, while the clips animate in place. Position tracks target Pelvis and the player has no root motion track.

| Library | Stored clips | Tracks | Unresolved targets |
| --- | ---: | ---: | ---: |
| runner_motion.tres | 24 | 528 | 0 |
| slide.res | 4 | 76 | 0 |
| dash.res | 5 | 95 | 0 |
| recovery.res | 4 | 76 | 0 |

Godot 4.8 headless loaded the existing runner scene and checked track paths against its skeleton. Counts precede the runtime slide replacements. This check covers binding paths only.

## Review status

Blender reopened the saved file with four cameras and no linked libraries. Each of the 47 evaluated meshes passed checks for closed edges, consistent winding, positive volume, nonzero face area and intersections between nonadjacent faces within that mesh. These checks apply to the static study. Separate forms still need production topology, fitting and deformation tests.

## Playable Raid prototype

[Running](raid_run.png) · [Sliding](raid_slide.png)

The runner now uses `assets/models/characters/runner_blockout.scn`. The catcher retains `runner_rig.scn`. The Blender source remains an unbound study. A separate export fits the arms to the original Athlete rig, adjusts the inner trouser volume and feet for slide clearance, and assigns provisional skin weights. Rookie keeps the black wristband. Other stance colors apply only to the band.

To rebuild from the project root, run these commands in order. The intermediate GLB goes under `.godot/`. Importing replaces the player prototype scene.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/blender/export_blockout.py
godot --headless --script tools/blender/import_blockout.gd
godot --headless --script tests/runner_animation_test.gd
```

The desktop screenshots show the actual Raid camera. The face guides and simplified hands are still visible. Production weighting, detailed modeling, expression keys and Android performance checks remain open.
