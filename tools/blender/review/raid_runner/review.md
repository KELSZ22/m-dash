# Raid runner

[Motion preview](motion.gif) · [In-game view](gameplay.png) · [Front, side and back](run.png)

The original GLB contains four figures in a single mesh. The leftmost figure faces forward with both arms clear of the torso. The fitted model keeps the spiked hair, sleeveless top, wristbands, striped trousers and bare feet. Its left fist was joined to the trousers, so the preparation script separates and closes the two surfaces before rigging.

Open [raid_runner.blend](raid_runner.blend) to edit the rigged character in Blender. The [GLB](raid_runner.glb) contains the mesh, texture and skin in the rest pose. Raid supplies the animations from its existing libraries. The face and fingers have no separate animation.

## Game integration

The player scene references `res://assets/models/characters/raid_runner.scn`. The catcher still uses `runner_rig.scn`. Only the packed scene is needed at runtime. The Blender review folder is excluded from Godot imports.

| Asset | In Godot |
| --- | --- |
| Geometry | 18,118 triangles and 16,006 vertices |
| Skeleton | 22 bones and 22 binds |
| Outfit and wristbands | Two surfaces sharing one 1536 × 1536 color texture with mipmaps |

The original normal and metallic/roughness maps are omitted. The `Band` surface retains its texture for Rookie. Other stances replace its material with their accent color.

## Rebuilding

Run these commands from the project root with Blender 5.3.1 and Godot 4.8. They replace generated files, so save any manual edits separately first. Skip the first command when starting with the included [isolated study](study.blend). Substitute the location of the original download if needed.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/blender/prepare_raid_runner.py -- "/path/to/b81d3e67e351d90803879361da64c4db.glb"
blender --background --factory-startup --python-exit-code 1 --python tools/blender/export_raid_runner.py
godot --headless --script tools/blender/import_raid_runner.gd
```

The packer checks the bone names, hierarchy, rest transforms and material slots before replacing the player asset. For a manually edited GLB, run only the last command. Keep the mesh named `Body` under `Athlete` and use the same bind pose.

## Checking the result

```sh
godot --headless --fixed-fps 60 --script tests/runner_animation_test.gd
godot --headless --fixed-fps 60 --script tests/obstacle_recovery_test.gd
godot --headless --fixed-fps 60 --script tests/camera_test.gd
```

The motion preview uses the Raid controller with an orbiting inspection camera and the course and HUD hidden. The in-game image uses the normal chase camera. Both were captured in Godot Compatibility on desktop. Android appearance, memory and frame time still need device testing.
