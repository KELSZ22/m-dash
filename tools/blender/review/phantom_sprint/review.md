# M-Dash sprint comparison

[60 FPS](phantom_60.mp4) · [30 FPS](phantom_30.mp4)

Both videos use the Godot 4.8 Raid session, seed 7403 and the live portrait chase camera at 360×640. The left panel shows the working tree at the start of this pass, including the existing urgent sprint. The right panel shows the new power sprint. Both runs received the same commands on the same physics ticks. The readouts below each panel show measured forward velocity, vertical field of view and distance from the start of that take.

| Video time | What to watch |
| --- | --- |
| 0.00–0.67 s | Normal arm drive and stride at 14 m/s |
| 0.67–1.47 s | Acceleration, sustained Dash through the first wall, deceleration |
| 1.47–2.00 s | Return to normal cadence and framing |
| 2.00–3.67 s | Maximum difficulty at 10,000 m, Dash, right lane change and return to centre |
| 3.67–14.67 s | The same two takes at one-third speed, using repeated frames |

## Measurements

| Scenario | Previous | Revised |
| --- | ---: | ---: |
| Starting pace → peak | 14 → 23.8 m/s | 14 → 23.8 m/s |
| Top pace → peak | 25 → 42.5 m/s | 25 → 42.5 m/s |
| Distance during the starting Dash | 15.16 m | 16.43 m |
| Distance during the top-speed Dash | 27.18 m | 29.33 m |
| Peak vertical FOV in the first take | 77.32° | 81.99° |

The ability already used a 1.7× multiplier. The revised curve uses the full 0.8 seconds, including launch and release, and a sweep lets the runner phase through a wall without losing part of a movement tick. The default cooldown remains five seconds. The 30 and 60 FPS captures share 60 Hz physics. Corresponding samples agree to the recorded precision. Separate 30 and 60 Hz physics checks measured 29.33 m through two adjacent obstacles at maximum difficulty.

In the baked loops the ankle travels 1.26 m fore to aft in Run, 1.29 m in Sprint and 1.39 m in DashSprint. The mean torso lean is approximately 31°, 35.5° and 41.6° respectively. The runtime keeps the cycle continuous and varies ground contact with measured travel. The hero has no facial bones or blend shapes. Head and neck alignment carry the forward gaze.

## Tuning and reproduction

- Adjust `forward_multiplier` in `features/parkour/abilities/phantom_dash.tres`. The route validator reserves the additional distance covered by the speed curve in its sightline check.
- The Phantom Dash group in `features/camera/chase_profile.gd` sets the 7° FOV gain, 0.23 m pullback, 0.10 m drop and 2.5° pitch adjustment. Reduced motion suppresses this profile.
- Rebuild only the new library with `godot --headless --script tools/build_power_sprint.gd`.
- Run `godot --fixed-fps 60 --resolution 360x640 --script tools/review_phantom.gd -- review` and repeat with 30. PNGs and CSVs go under `.godot/phantom/`. Blender 5.3 encoded the side-by-side videos.

The captures use desktop Compatibility rendering on Intel UHD 630. Fixed-FPS playback verifies timing and framing. Android frame pacing, touch feel and thermal performance still need a device run.

## Verification notes

All 20 Godot test scripts passed. The slide handoff check also passed with 30 and 60 Hz physics. The updated tests cover 27 Dash start offsets, contact across two adjacent hazards, the first unprotected turn, lean and ankle travel, and portrait framing at 720×1280, 720×1440 and 720×1600. The difficulty test checks 25,600 seeded rows. The world test separately replays 20,000 rows and streams 1,200.

A separate desktop timing check repeatedly triggered Dash and reversed lanes at maximum difficulty with hazard collisions disabled. The final paired runs measured 3,600 frame intervals each at 360×640 with vsync off. Median intervals were 1.42 ms before and 1.41 ms after, with both 95th percentiles at 1.83 ms. Other runs varied by more than the difference. This comparison covers the desktop renderer and simulation only. A failed activation invalidated one earlier timing run, so the final pair used scripted input alone.
