# Feet-first slide

The editable Blender action uses 60 fps. Frames 0–16 are the drop, 16–32 the repeating glide, and 32–48 the push into running. The [approved 51° pose](../slide_pose_deep/side.png) anchors both ends of the glide. The separate impact reaction uses frames 52–64. Frames 48–52 are excluded from the Godot library.

Godot controls forward movement and collision clearance. The movement resource sets the low-state duration, entry time and recovery time. The glide repeats until both the timer and overhead clearance allow the runner to rise.

## Rebuild

Run from the project root. The first command rebuilds the working take and GLB in `.godot/slide/`. To preserve hand edits, export the edited take to `.godot/slide/slide.glb` instead, using the active action, frame range, Y up and forced sampling. The second command creates `assets/animations/slide.res`. The last command records the gameplay and orthographic PNG sequences in `.godot/slide/frames/`.

```
blender -b -t 4 -P tools/blender/export_slide.py
godot --headless --script tools/blender/import_slide.gd
godot --fixed-fps 60 --script tools/review_slide.gd
```

The review scene adds a beam to the opening stretch of Raid and commands a right lane change followed by a slide. The skeleton view draws the actual joints over the skinned mesh. The horizontal line marks the roof. Slow motion plays the side capture at one-third speed.
