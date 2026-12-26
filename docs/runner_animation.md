# Athletic runner animation

The existing mesh, skin, rest skeleton, materials, keyboard actions and swipe
recognizer are preserved. Animation is in place; `Runner` still owns displacement.
The supplied Run / Entry / Lower / Slide / Hold / Exit / Recover / Run reference
informs the supported lunge, asymmetric low slide and recovery poses.

## Files and configuration

- `assets/animations/runner_motion.tres`: nine skeletal clips baked at 60 samples
  per second: Idle, Run, Sprint, Jump, Fall, Land, SlideEnter, SlideLoop, SlideExit.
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
- `tools/review_runner_motion.gd`: renders exact clip samples and controller-driven
  portrait gameplay samples into the ignored `.godot/animation_review/` directory.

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
# economy_test and world_test in tests/ with the same headless options.
& $godotExe --path . --fixed-fps 60 --script tools/review_runner_motion.gd
```

All seven suites passed. Checks cover loop seams, root-motion exclusion, planted
foot drift, arm/leg opposition, skinned mesh floor clearance, live slide blends,
speed changes, lane changes, jumping/landing, slide/ability conflicts, overhead
clearance on both solid layers, pause/resume, collision stop and scene restart.
Existing runner tests inject keyboard and synthetic touchscreen swipe events.
The world regression validates/replays 20,000 planned rows and traverses 1,200
rows with bounded chunks, coins, node count and memory.

Measured Run stance drift is about 0.00185 m over the checked contact window.
The held slide reaches about 0.741 m, inside the 0.76 m low collider. Baked Run
soles can penetrate about 0.0022 m; geometry tests allow 0.005 m for numerical and
skin deformation tolerance. These are sampled checks, not universal guarantees.

Initial visual review exposed stale global transforms in offline authoring;
direct composition of local poses fixed that. Geometry checks then exposed
floor arcs during entry/recovery and live crossfades. Explicit ankle trajectories
and bounded transition contact correction fixed the tested cases. Headless runs
emit an existing Windows root certificate store warning; rendered runs succeed.

## Outstanding review

- The reference is adapted to the current character's proportions and low
  collider; torso recline is deeper than the stick figure reference.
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
