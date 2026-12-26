# Athletic runner animation

The fifteen in-place clips include the [Front Flip stunt](front_flip.md).
The existing skeleton and character appearance are unchanged.

## Jump, landing and slide

Runner records downward speed immediately before move_and_slide and emits
landed only after an airborne body confirms floor contact. Animation and
camera listen independently. JumpStart compresses during the initial lift
without delaying input. JumpRise gives way to JumpApex near zero vertical
velocity. Fall opens the legs and holds the contact pose if the ground is
still below the runner. Walking off an edge enters Fall directly.

| Contact speed | Reaction | Measured lowest pelvis |
| --- | --- | --- |
| Below 6 m/s | LandLight | 0.706 m |
| 6 to below 12 m/s | LandNormal | 0.623 m |
| 12 m/s and up | LandHeavy | 0.516 m |

Runner/Visual exposes both speed boundaries, apex speed, action crossfade,
landing duration and recovery duration. Recovery yields immediately to
new gameplay actions. FollowCamera uses a single smooth downward pulse
scaled by contact speed. Set landing_dip to zero to disable it. The default
is 3.5 cm at 10 m/s with a 0.21 second return and no roll or FOV kick.

SlideEnter lowers through a lunge into an asymmetric forward fold with
one extended leg and a bracing hand outside the bent knee. SlideLoop
stays below 0.724 m. SlideExit pulls the extended leg back before Recovery.
The low collider engages immediately. The entry silhouette takes time to
lower, so very late slides can visually overlap an obstacle. Ground
clearance measurements use the flat course and do not test self-contact.
The open fingers have no individual bones.

The existing mesh, skin, rest skeleton, materials, keyboard actions and swipe
recognizer are preserved. Animation is in place; `Runner` still owns displacement.
The supplied Run / Entry / Lower / Slide / Hold / Exit / Recover / Run reference
informs the supported lunge, asymmetric low slide and recovery poses.

## Files and configuration

- `assets/animations/runner_motion.tres`: fifteen in-place clips. Jump and slide poses use
  approximately 120 samples per second. Front Flip retains its 60 Hz bake.
  Only pelvis offsets and bone rotations are animated. There are no Root tracks,
  bone scale tracks, mesh edits, runtime sine oscillators or animation dependencies.
- `features/player/runner_animation.gd`: an AnimationTree state machine created
  per character. Run/Sprint use distance-based time scaling and synchronized
  transitions. Lane changes leave playback alone. Exported fields control the
  library, rig bindings, stride lengths, sprint threshold, blend/landing times
  and short-transition foot contact correction. Different skeletons need matching
  clips and leg bindings; this is not an automatic retargeter.
- `features/player/movement_config.gd`: `slide_seconds` remains the minimum low
  gameplay duration; `slide_entry_seconds` and `slide_recovery_seconds` control
  presentation timing. A blocked ceiling extends SlideLoop until recovery fits.
- `features/player/runner.gd`: removes vertical visual squashing, checks every
  solid collision layer and the full slide footprint before standing, preserves
  forward motion, and exits sliding into Fall when leaving the floor.
- `features/player/runner.tscn`: the low box is lengthened to 1.5 m for the slide.
- `features/stances/stance_visual.gd`: keeps existing appearance configuration;
  removes whole-model sine sway/lean that competed with skeletal foot planting.
- `tools/build_runner_animations.gd`: repeatable offline pose authoring. Foot
  trajectories, body key poses and arm angles are explicit tables; a two-bone
  solve supplies knee articulation. Entry/recovery pass through a supported
  lunge. Foot targets are solved again after pose blending to avoid floor arcs.
- `tests/runner_animation_test.gd`: clip, skinned geometry and live integration
  checks using the project's existing SceneTree test style.
- `tools/review_runner_motion.gd`: renders 72-frame sheets in the ignored
  `.godot/impact_review/` directory at a fixed 60 fps. Orthographic views follow
  the runner vertically and hide the course. The gameplay view uses the live
  camera in the right lane with obstacles and HUD visible.

Pause freezes both gameplay and animation. Game-over holds the last pose; scene
reload resets all clocks. The movement state determines priority: airborne,
sliding, recovery/landing, then speed-based locomotion. Jump input remains locked
while sliding; lane input remains available.

## Validation performed

Godot 4.8 stable, Compatibility renderer, Windows, Intel UHD 630. No dependencies
or test framework were installed. Commands below use the installed console binary:

```powershell
$godotExe = 'D:/Windows/Installers/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
& $godotExe --headless --path . --script tools/build_runner_animations.gd
& $godotExe --headless --fixed-fps 60 --path . --script tests/runner_animation_test.gd
# Also run foundation_test, runner_test, parkour_test, loadout_test,
# economy_test, camera_test, front_flip_test and world_test in tests/ with the same headless options.
& $godotExe --path . --fixed-fps 60 --script tools/review_runner_motion.gd
```

All nine suites passed. Checks cover loop seams, root-motion exclusion, planted
foot drift, arm/leg opposition, skinned mesh floor clearance, live jump and slide blends,
speed changes, lane changes, jumping/landing, slide/ability conflicts, overhead
clearance on both solid layers, pause/resume, collision stop and scene restart.
Existing runner tests inject keyboard and synthetic touchscreen swipe events.
The world regression validates/replays 20,000 planned rows and traverses 1,200
rows with bounded chunks, coins, node count and memory.

The held slide reaches about 0.723 m, inside the 0.76 m low collider.

Initial visual review exposed stale global transforms in offline authoring;
direct composition of local poses fixed that. Geometry checks then exposed
floor arcs during entry/recovery and live crossfades. Explicit ankle trajectories
and bounded transition contact correction fixed the tested cases. The world test emitted one Jolt job queue warning and completed.

## Outstanding review

- The reference is adapted to the current character's proportions and low
  collider. The attached images supplied the poses because the three named
  reference files were missing from assets/references.
- The original rig has no finger joints, so its open hand shape is retained.
- Jump/Fall currently use simple held airborne poses; they can receive further
  artistic polish without changing the controller or state graph.
- Visual review used rendered side and portrait gameplay captures, not an
  interactive editor play session. Human approval of the animation feel remains.
- No physical Android run, Android performance profile, real touchscreen test
  or full aspect-ratio matrix was performed. Transition sole probes assume the
  current upright, flat rooftop course; slopes and stairs need separate testing.

No commits, asset downloads, character appearance changes or project setting
changes were made for this task. Pre-existing uncommitted files remain in place.

## Parkour running posture V3

The Blender A-pose has one bone per hand. During running the wrist turns the
open palm inward and the leading elbow folds to bring the hand toward the
upper chest. The rig has no finger articulation. Cyclic Hermite curves carry
the swing through intermediate poses and match stance travel at contact.
The slide endpoints inherit the new stride. The controller and camera are unchanged.

On Runner/Visual, run and sprint lean default to 17.5 and 21.5 degrees. These
values offset the baked torso motion above the pelvis. Lane lean defaults
to 6 degrees and follows lateral velocity. Posture blend seconds controls
the time to cover about 95% of the adjustment. Gaze stays aligned with
the clip. Stride metres control playback speed relative to travel. Keep
both at 5 for the authored foot lock. Blend seconds sets state crossfades.

The editable FOOT, ARM and BODY tables in `tools/build_runner_animations.gd`
use 30 fps source frames, with four baked samples per frame. Frame 0 starts
on the right foot, 4 compresses, 8 passes and 12 drives into flight. Frame
16 mirrors the contact and 32 closes the loop. The slide uses the left-foot
support pose. At 10 m/s gameplay advances 32 source frames in half a second.

The supplied images guided the poses. The written timing table takes precedence
over the conflicting frame 16 caption. Godot measured pelvis-to-neck slant
of 16.31?19.19 degrees for Run and 19.86?22.77 degrees for Sprint.
Minimum sampled sole clearance exceeded 2.9 mm across 256 intervals per
clip. Planted right ankle drift along the travel axis stayed below 1 mm
at the baked keys. Lateral lane shifts have no separate foot locking.

Render with `--path . --fixed-fps 64 --script tools/review_posture.gd -- v3`.
The four 8 by 4 image sheets in `.godot/posture/` show matching frames
from the side, front, rear and actual chase camera. The capture tick rate
only applies to the review script. The scenery resets when replaying
the gameplay segment. Physical Android testing remains outstanding.
