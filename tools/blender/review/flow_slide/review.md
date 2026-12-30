# Ground slide review

[60 FPS comparison](slide_60.mp4) · [30 FPS comparison](slide_30.mp4) · [Inspection views](views.jpg) · [Gameplay views](gameplay.jpg)

The left panel shows the previous slide and the right panel shows the new one. Both received the same inputs in the Godot 4.8 Raid session. Each video plays eight takes at normal speed for 12 seconds, then repeats them at one-third speed: portrait gameplay, side, front, rear, three-quarter, maximum difficulty, an overhead beam and consecutive slides.

## Motion

The chest and right palm lead the drop, the hips follow and the left heel extends last. During the sustain the hips, torso, head and limbs drift with staggered timing. On recovery the lead leg sweeps back and the tucked leg steps through into the right strike of the sprint. The pose mirrors the reference so the existing right-hand contact and recovery clips stay compatible.

The existing `SlideEnter`, `SlideSustain` and `SlideExit` identifiers are reused. The sustained pose peaks at 0.89 m inside the unchanged 1.02 m collider.

## Tuning

- `features/player/default_movement.tres`: entry 0.12 s, sustain 0.35 s, recovery 0.18 s. Recovery overlaps running, so a jump or another slide is accepted immediately. `slide_lookahead_seconds` (0.18 s) lets the sustain continue when an overhead obstacle lies within that much travel at the current velocity.
- `features/camera/portrait_chase.tres`: 0.22 m drop, 0.22 m pullback, 1.5° tilt relief and 0.16 s response.

At 60 Hz the largest forward camera step fell from 9.9 cm to 3.4 cm. The largest vertical step in open running is 3.4 cm.

## Verification

All 21 headless test scripts passed, and the slide handoff check passed at 30 and 60 Hz. `tests/flow_slide_test.gd` covers consecutive slides, forward travel, collision sync, camera travel, clearance, configured timing, lane changes and the Air Roll split at 30 and 60 Hz. Physical Android performance and touch feel remain unverified.

```sh
godot --headless --script tools/build_flow_slide.gd
godot --headless --fixed-fps 60 --script tests/flow_slide_test.gd
godot --fixed-fps 60 --resolution 360x640 --script tools/review_flow_slide.gd -- review
```
