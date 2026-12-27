# Phantom Dash

Press F with the default loadout or tap slot two. Jump or slide interrupts the dash. Lane changes preserve it. The effect in `features/parkour/abilities/phantom_dash.tres` controls the five phase lengths, speed, airborne eligibility and contact policy. The total duration is their sum. The existing camera's speed FOV increase and FOV response settings control the zoom.

## Checking footwork

Use `slow_motion.gif` for the side view at one third speed. The horizontal line marks the floor in the three isolated views. During braking the right shoe plants, sweeps back and lifts as the left foot lands. Preserve the left strike at frame 48 because the animation tree resumes Run or Sprint at half a stride. Run `godot --headless --fixed-fps 60 --script tests/dash_test.gd` to check entry from six stride positions and catch forward movement of the planted foot during recovery.

## Editing the motion

Open `dash.blend` and edit the Dash action on Athlete. The scene runs at 60 FPS. Frame boundaries are 0, 6, 14, 30, 38 and 48. Match the poses at 14 and 30 for the moving hold. Export the selected rig and body as GLB with active actions, frame range, Y up and forced sampling to `.godot/dash/dash.glb`. Keep the pelvis in place horizontally.

To rebuild from the Python pose keys instead, run the first command below. It regenerates the working Blender file and GLB under `.godot/dash/`. Skip that command when using a hand-edited GLB. The second command creates the runtime animation library. The third captures the real Raid scene as PNG frames in `.godot/dash/frames/`.

```
blender -b -t 4 -P tools/blender/export_dash.py
godot --headless --script tools/blender/import_dash.gd
godot --fixed-fps 60 --script tools/review_dash.gd
```
