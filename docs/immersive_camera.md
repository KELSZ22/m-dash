# Immersive third-person camera

The gameplay camera now sits closer and lower while preserving the existing
`FollowCamera` Camera3D node, target reference, scenes, portrait settings and
Compatibility renderer. Character meshes, movement, abilities and UI are unchanged.

## Defaults and tuning

Select `FollowCamera` in either Raid scene and edit its script properties:

| Property | Default | Purpose |
| --- | --- | --- |
| `camera_distance` | 3.3 m | Close follow distance behind the player |
| `camera_height` | 1.85 m | Base height above the roof |
| `downward_tilt` | 8 degrees | Fixed pitch; yaw and roll remain level |
| `base_fov` | 80 degrees | Vertical perspective FOV; portrait keeps height |
| `speed_fov_increase` | 5 degrees | Maximum gradual FOV increase at high speed |
| `cruising_speed` / `maximum_fov_speed` | 10 / 18 m/s | Speed range for the FOV effect |
| `horizontal_tracking` | 0.85 | Partial lane tracking |
| `maximum_lateral_offset` | 0.35 m | Bounds camera lag so fast lane changes stay framed |
| `jump_tracking` / `maximum_jump_rise` | 0.25 / 0.65 m | Gentle vertical following target |
| `forward_response` | 14 | Speed-change damping with velocity lead |
| `horizontal_response` / `vertical_response` | 12 / 6 | Lane and height damping |
| `fov_response` | 3 | FOV easing rate |
| `collision_radius` / `collision_margin` | 0.16 / 0.04 m | Swept lens clearance |
| `camera_collision_mask` | 1 + 2 | Roofs and obstacles; ignores the player |
| `ground_collision_mask` | 1 | Ground height ray |
| `obstruction_lookahead` | 0.35 s | Anticipate overhead camera obstructions |
| `low_clearance_height` | 0.80 m | Temporary lower path when an overhead beam blocks the lens |

Exponential smoothing handles forward speed changes without a permanent
speed-dependent trailing gap. The camera follows ground height and a fraction of
jump elevation, never skeletal head bob or slide posture. Head/feet framing guards
can override the normal height target to preserve the shot, including boosted
jumps. The lower screen region is reserved for the existing HUD.

The camera uses a reusable sphere shape and physics sweeps as a SpringArm3D
equivalent. An obstruction retracts the camera immediately to avoid intersection;
clearance recovery eases outward. A predicted beam obstruction lowers the camera
toward a clearer path before impact, then eases back. This replaces an initial
prototype that dropped abruptly under beams. Pitch and roll do not change during
clearance adjustments. No collision-dependent FOV jumps or character hiding are used.

Pause freezes camera updates. Game-over holds the shot. A newly loaded scene
resets follow/FOV state, and course origin rebasing shifts the cached anchor safely.

## Files changed for this task

- `features/camera/follow_camera.gd`: replaces the distant fixed-offset follow.
- `tests/camera_test.gd`: framing, collision, smoothing and state checks.
- `tools/review_camera.gd`: controller-driven rendered captures, without writing
  a player profile, under the ignored `.godot/camera_review/` directory.
- This report. Previously staged animation/Front Flip work remains preserved.

## Validation

Used the installed Godot 4.8 stable console executable on Windows. Rendered
captures used Compatibility / OpenGL on Intel UHD 630.

```powershell
$godotExe = 'D:/Windows/Installers/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
& $godotExe --headless --fixed-fps 60 --path . --script tests/camera_test.gd
& $godotExe --path . --fixed-fps 60 --script tools/review_camera.gd
```

The camera suite passes at 720x1280, 720x1440 and 720x1600. It projects the
character's skinned mesh vertices, checking full head-to-feet bounds and HUD
clearance during run, sprint, lane changes, jump/landing, slide/recovery,
Front Flip, Air Spin and Air Boost. It also checks all three lane centers 12 m
ahead, fixed horizon, gradual FOV, configured cruising distance, pause, game-over,
origin rebase, sphere clearance from a wall/beam/player and damped arm recovery.

The beam case's largest vertical step fell from approximately 1.05 m to 0.191 m
per 60 Hz tick after predictive clearance smoothing. An obstruction appearing
without warning can still require immediate retraction for collision safety.

All nine suites passed: camera, foundation, runner, runner animation, Front Flip,
parkour, loadout, economy and world. Existing tests also cover input and scene
restart. World checks traversed 1,200 rows with bounded node count and memory.
Rendered run, tall portrait, sprint, lane transition, jump apex, slide and stunt
captures were inspected. No remaining script/test failures were observed.

## Outstanding checks and limits

- Physical Android playtesting, touch feel, performance profiling and human
  approval of camera comfort remain. Fixed-timestep capture is not an FPS benchmark.
- Tuning assumes the current approximately 1.8 m character and flat rooftop course.
  New character proportions, slopes, tightly enclosed spaces or extreme occlusions
  need the same framing/collision review; this does not fade obstructing walls.
- Sweeps prioritize collision safety over holding the exact 3.3 m distance.
  Temporary clearance adjustments can move the lens below its normal base height.

No dependencies, downloads, commits, project settings or unrelated gameplay
changes were made. Restart an already-running game to load the new camera setup.
