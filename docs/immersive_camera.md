# Raid opening and portrait camera

Play the project with F5 to start mid-stride. The project launches
`modes/raid/session.tscn`, which inherits `main.tscn`. Running the base scene
directly still starts gameplay immediately.

## Rendered previews

| Recording | What to look for |
| --- | --- |
| [Stride comparison](camera_review/stride_comparison.webm) | Synchronized rear and front views at quarter speed. The updated knees and toes track forward through heel recovery |
| [Running start and movement](camera_review/running_start.webm) | Foot contact, face reveal, side tracking, chase at 3 s, lane change, jump, slide and Dash |
| [Collision and recovery](camera_review/catcher_recovery.webm) | Wall impact, catcher warning, 100 m recovery and return to close follow |
| [Tall portrait](camera_review/tall_dash.webm) | 9:20 framing and a Dash through the first wall |

The videos are outside the game import path via `.gdignore`. The comparison
uses the original and revised Run clips on the same rig. The three gameplay
recordings use the revised clips.

## Timing and control

`modes/raid/raid_opening.gd` tracks the live character across a temporary
extension of the starting roof. At the default pace the runner covers 21 m
before reaching the original starting line. The existing run clip uses actual
velocity for cadence. Soft contact shadows follow the feet on the flat roof.

| Time in seconds | Action |
| --- | --- |
| 0–0.49 | Track the running feet at 5.5 m/s |
| 0.49–1.34 | Rise toward the face at a three-quarter angle |
| 1.38–2.22 | Move alongside as the runner accelerates from 1.60 to 2.40 seconds |
| 2.07–3.00 | Curve into the live chase transform and FOV, then enable controls and HUD |

Tap Skip or press Space, Enter or Escape to take control immediately at the
current location. A restart uses a 0.48 s transition. Loadout → Reduce camera
motion saves the preference in `user://camera.cfg`. This skips future openings
and suppresses stride bob, impact and landing dips, slide drop and speed or
warning FOV changes. Catcher framing and collision clearance remain active.

## Tuning

Edit the Profile on FollowCamera. The default resource is
`features/camera/portrait_chase.tres` with defaults from `chase_profile.gd`.
The chase camera stays active throughout the opening so the handoff preserves
velocity and the running animation.

| Setting | Default |
| --- | --- |
| Distance and height | 3.0 m and 1.78 m |
| Vertical FOV and downward pitch | 75° and 10° |
| Lane tracking and maximum offset | 91% and 0.29 m |
| Jump tracking and maximum rise | 32% and 0.65 m |
| Stride movement and slide drop | 0.009 m and 0.12 m |
| Forward, lateral, vertical and FOV response rates | 14, 17, 6 and 3 per second |
| Maximum speed FOV increase | 3.6° |

`features/catcher/catcher_config.tres` adds 1.85 m distance, 1.1 m height
and 1.5° FOV over 0.45 s. The profile adds 7.5° of tilt. Extra pullback
accounts for the gap and lane separation, with a 7.2 m/s limit on the
combined change. Ledge shots ease back toward the player. The warning
blend reverses after a successful Dash or 100 m of qualifying travel.

The camera uses exponential smoothing, swept sphere clearance and predictive
beam checks. Sudden obstructions can require immediate retraction. The runner
signals protected passes to the camera so a bypassed wall cannot block the
view. Course chunks hide passed coin meshes independently of pickup physics.

## Validation

Run from the project root with Godot 4.8.

```sh
godot --headless --fixed-fps 60 --script tests/raid_opening_test.gd
godot --headless --fixed-fps 60 --script tests/runner_animation_test.gd
godot --headless --fixed-fps 60 --script tests/camera_test.gd
godot --headless --fixed-fps 60 --script tests/catcher_recovery_test.gd
godot --headless --fixed-fps 60 --script tests/dash_test.gd
godot --disable-vsync --audio-driver Dummy --fixed-fps 30 --script tools/review_raid_session.gd
```

The review tool drives a separate session with player saves disabled. It
writes PNG sequences under `.godot/raid_review/`. The captures were inspected
using the Compatibility renderer on an Intel UHD 630. Headless framing checks
at 720×1280, 720×1440 and 720×1600 measured the running character at 35–40%
of screen height. Physical Android touch, comfort and frame pacing still need
device testing. Fixed-timestep recordings do not measure device performance.
