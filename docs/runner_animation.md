# Athletic runner animation

The 24 in-place clips include the [Front Flip stunt](front_flip.md).
The existing skeleton and character appearance are unchanged.

## Obstacle reactions and pursuit

Protection gets first refusal in Runner. An unprotected hazard sends its
contact normal to the Impact child. The struck obstacle is removed until
the course pool reuses it. No floor or unrelated collider is disabled.
Airborne and sliding states take priority, then lateral contact normals,
then the obstacle's impact_kind metadata. Hurdles are light. Unmarked
frontal hazards are heavy.

| Runner/Impact profile | Speed retained | Hit duration | Speed recovery |
| --- | ---: | ---: | ---: |
| Light | 82% | 0.10 s | 0.16 s |
| Side, left or right | 66% | 0.14 s | 0.22 s |
| Heavy | 50% | 0.16 s | 0.24 s |
| Airborne | 64% | 0.21 s | 0.35 s |
| Slide | 62% | 0.21 s | 0.32 s |

Each profile sets severity for the camera pulse. The shared restoration
Curve uses normalized time and speed, defaulting to smoothstep. Contacts
during a reaction or the 0.32 second grace period clear the hazard without
stacking penalties. Steering remains available. An interrupted slide keeps
its low collider until the recoil ends and the standing footprint clears.
An airborne hit holds the brace during ascent and enters LandHeavy on
confirmed ground contact. Direct hits cancel incompatible abilities.

## Catcher pursuit

The first qualifying player penalty starts a warning. The next qualifying
penalty during that warning stops the run. A successful Phantom Dash or
100 m of qualifying forward travel clears pressure. Proximity and the
catcher's own impacts never add player failures. Raid waits for Caught to
finish before showing Restart.

The catcher has its own CharacterBody3D on layer 8, a forward Area3D
watching hazards and a manually advanced AnimationTree. Its collision
mask includes floors (1), shared hazards (2) and passed hazards (16)
retained for the hidden catcher.
It samples the player's occupied lane and separation. Course pace supplies
the baseline for its bounded acceleration. Tune the decision interval,
lookahead, lane duration and impact penalty in
`features/catcher/catcher_config.tres`.

| Motion state | Entry and exit |
| --- | --- |
| INACTIVE | Hidden between warnings. The body continues along the course so a reveal needs no repositioning. |
| PURSUIT | A warning starts or a maneuver finishes. The next lane decision, obstacle, ramp or pressure change takes priority. |
| LANE_TRANSITION | A safe adjacent lane is selected. The catcher commits to the cut until completion or contact. |
| OBSTACLE_RESPONSE | A live hurdle or beam enters range. A jump leads to flight, a slide ends after the beam clears. |
| IMPACT | First contact with a solid hazard. The brace lasts for the configured impact time. |
| RECOVERY | After impact the catcher redirects, crouches or climbs at reduced speed. The penalty expires independently of player recovery. |
| RAMP_TRANSITION | Crossing the takeoff lead starts the launch section of the catcher's own arc. |
| AIRBORNE | The jump or ramp launch finishes. Physical roof contact starts landing. |
| LANDING | A short landing blend returns to pursuit or the pending pressure state. |
| LOSING_DISTANCE | Pressure clears. Retreat ends when hidden or a new warning starts. |
| CAPTURE | After the second qualifying penalty, the catcher finishes its approach and plays Tag within reach. Restart creates a fresh controller. |

Run `tests/independent_catcher_test.gd` at fixed frame rates of 30 and 60.
It exercises both physics rates, late contacts and maximum course pace.

Run tests/impact_test.gd with the headless options below. To regenerate
the screenshots use the same command without --headless and append
-- preview. Images are stored in .godot/collision_review/.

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

SlideEnter drops from the run into a low athletic slide: the lead leg
extends along the roof, the trail knee stays bent and low, one hand
supports beside the hip and the other arm trails for balance. SlideLoop
stays below 0.766 m. SlideExit lifts the body and returns the feet under
the hips before Recovery. The low collider engages immediately. The entry
silhouette takes time to lower, so very late slides can visually overlap
an obstacle. Ground clearance measurements use the flat course and do not
test self-contact. The open fingers have no individual bones. This rig's
head volume needs a deeper fold than a 30–40° reference sheet to remain
inside the 0.76 m slide collider.

The existing mesh, skin, rest skeleton, materials, keyboard actions and swipe
recognizer are preserved. Animation is in place; `Runner` still owns displacement.
The supplied Run / Entry / Lower / Slide / Hold / Exit / Recover / Run reference
informs the supported lunge, asymmetric low slide and recovery poses.

## Files and configuration

- `assets/animations/runner_motion.tres`: 24 in-place clips. Jump and slide poses use
  approximately 120 samples per second. Front Flip retains its 60 Hz bake.
  Only pelvis offsets and bone rotations are animated. There are no Root tracks,
  bone scale tracks, mesh edits, runtime sine oscillators or animation dependencies.
- `features/player/runner_animation.gd`: an AnimationTree state machine created
  per character. Run/Sprint use distance-based time scaling and synchronized
  transitions. Lane changes leave playback alone. Exported fields control the
  library, rig bindings, stride lengths, sprint threshold, blend/landing times
  and short-transition foot contact correction. Different skeletons need matching
  clips and leg bindings; this is not an automatic retargeter.
- `features/player/movement_config.gd`: `slide_seconds`, the minimum low
  gameplay duration, is `slide_entry_seconds` + `slide_sustain_seconds`.
  `slide_recovery_seconds` overlaps running. A blocked ceiling, or an overhead
  obstacle within `slide_lookahead_seconds` of travel, extends SlideSustain.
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

Pause freezes both gameplay and animation. Capture takes priority over
ordinary hit recovery. Scene reload resets all clocks.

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

All ten suites passed. Checks cover loop seams, root-motion exclusion, planted
foot drift, arm/leg opposition, skinned mesh floor clearance, live jump and slide blends,
speed changes, lane changes, jumping/landing, slide/ability conflicts, overhead
clearance on both solid layers, pause/resume, collision stop and scene restart.
Existing runner tests inject keyboard and synthetic touchscreen swipe events.
The world regression validates/replays 20,000 planned rows and traverses 1,200
rows with bounded chunks, coins, node count and memory.

The held slide reaches about 0.765 m, inside the 0.76 m low collider.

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

On Runner/Visual, run and sprint lean default to 18.6 and 22.4 degrees. These
values offset the baked torso motion above the pelvis. Lane lean defaults
to 7 degrees and follows lateral velocity. Posture blend seconds controls
the time to cover about 95% of the adjustment. Gaze stays aligned with
the clip. Stride metres control playback speed relative to travel. Keep
both at 5 for the authored foot lock. Blend seconds sets state crossfades.

The editable FOOT, ARM and BODY tables in `tools/build_runner_animations.gd`
use 30 fps source frames, with four baked samples per frame. Frame 0 starts
on the right foot, 4 compresses, 8 passes and 12 drives into flight. Frame
16 mirrors the contact and 32 closes the loop. The slide uses the left-foot
support pose. At 10 m/s gameplay advances 32 source frames in half a second.

The supplied images guided the poses. The written timing table takes precedence
over the conflicting frame 16 caption. A later run-cycle polish kept the same
five-metre plant, then increased swing height, arm pump, counter-rotation and
rear-view stance width. Godot measured pelvis-to-neck slant of 16.90–19.69
degrees for Run and 20.33–23.16 degrees for Sprint. Run ankle lift reached
0.622 m. Minimum sampled sole clearance stayed above 1.9 mm on Run.
Planted right ankle drift along the travel axis stayed below 1 mm at the
baked keys. Lateral lane shifts have no separate foot locking.

Render with `--path . --fixed-fps 64 --script tools/review_posture.gd -- v3`.
The four 8 by 4 image sheets in `.godot/posture/` show matching frames
from the side, front, rear and actual chase camera. The capture tick rate
only applies to the review script. The scenery resets when replaying
the gameplay segment. Physical Android testing remains outstanding.
