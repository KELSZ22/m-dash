# M-Dash runner in Raid

[Warm white skin, four views](skin_turnaround.png) · [Gameplay](raid_run.png) · [Slide](raid_slide.png) · [Motion preview](raid_motion.gif)

The Blender turnaround uses the original studio lights and cameras. Only the skin swatch changes to warm white (`#FFE6D6`). The two 720 × 1280 gameplay captures show the cooler light in Raid. The GIF uses the player controller and a rotating inspection camera in Godot with the course and HUD hidden. It covers running, jumping, landing, sliding and dashing.

## Editing

- [Original Blender study](runner_form.blend) and [original turnaround](turnaround.png) preserve the first palette, the editable clothing and the studio.
- [Rigged Blender mesh](runner_form_rigged.blend) contains the fitted player with the new skin color. Inspect the `Color` attribute in the solid viewport. The separate `Band` material lets stances tint the wristbands. Rookie uses the original black bands.
- [GLB](runner_form.glb) contains the mesh, skin and rest pose. Raid uses its existing animation libraries. The player scene loads `assets/models/characters/runner_form.scn`. The catcher retains `runner_rig.scn`.

To reproduce the game model, run the following commands from the project root. The first command regenerates the rigged blend and GLB from the original study and the existing Athlete rig. Save any manual edits to those generated files separately before rebuilding. The second command checks the bone hierarchy and rest transforms before writing the packed player scene.

```sh
blender --background --factory-startup -noaudio --python-exit-code 1 --python tools/blender/export_runner_form.py
godot --headless --script tools/blender/import_runner_form.gd
```

## Verification

| Loaded in Godot | Previous blockout | Detailed runner |
| --- | ---: | ---: |
| Vertices | 32,940 | 26,862 |
| Triangles | 64,936 | 51,292 |
| Surfaces | 9 | 2 |
| Skeleton bones | 22 | 22 |

Blender reopened the fitted mesh with normalized weights, no open or nonmanifold edges and no zero-area faces. Godot reported 22 skin binds. The animation tests sampled 33 clips. A separate check of every vertex on the main body surface during sliding wall recovery found about 1 mm of minimum floor clearance after fitting the inner trouser knee. All five stances preserved the body material.

The face stays neutral and the hands stay clenched. Color comes from vertex colors. The game renderer can quantize those colors slightly. The desktop checks used Godot 4.8 Compatibility on Intel UHD 630. Android frame time, memory and appearance still need physical device testing.
