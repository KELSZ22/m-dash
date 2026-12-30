# Air Roll review

[60 FPS comparison](air_roll_60.mp4) · [30 FPS comparison](air_roll_30.mp4)

The left panel shows the previous working copy. The right shows the new Air Roll. Both use the same inputs, course setup, hero and 60 Hz physics clock. Each 32.4-second video plays six takes at normal speed, then repeats them at half speed. Each panel is a 360 × 640 Godot capture. The labels show gameplay motion, so Run or Sprint appears as soon as control returns, while the shoulders are still rising.

| Take | Normal speed | Half speed | What to watch |
| --- | ---: | ---: | --- |
| Portrait | 0.0 s | 10.8 s | The lens follows the dive without a second landing dip. |
| Side | 1.8 s | 14.4 s | The knees gather before the shoulders roll through and the lead foot takes the first step. |
| Rear | 3.6 s | 18.0 s | The hands close around the tuck and separate into the stride. |
| Maximum pace | 5.4 s | 21.6 s | The runner travels at 25 m/s with the same turn timing as at 14 m/s. |
| Low beam | 7.2 s | 25.2 s | The runner stays low until the shoulder clears. |
| Phantom Dash | 9.0 s | 28.8 s | Down cancels the airborne 42.5 m/s boost. The roll carries the normal maximum pace of 25 m/s. |

## Timing and clearance

The entry and rotation share a 0.50 s clip. The first 0.15 s gathers the limbs and starts the turn. Touchdown follows actual roof contact. A geometry check can lengthen the compact part under a beam. The 0.20 s return overlaps the live sprint and accepts another command. Without an obstruction, the runner covers 9.8 m at 14 m/s or 17.5 m at 25 m/s over 0.70 s.

At 60 Hz the largest single vertical camera step from Down through recovery changed as follows.

| Take | Previous | Updated |
| --- | ---: | ---: |
| Normal | 29.4 cm | 10.6 cm |
| Maximum | 24.1 cm | 9.2 cm |
| Beam | 22.7 cm | 17.6 cm |
| Dash cancellation | 15.3 cm | 5.7 cm |

## Verification

All 20 headless test scripts passed in Godot 4.8. The Air Roll checks cover continuous travel, single touchdown, joint angles, lane changes, early and late dives, roof and beam clearance, real penalties, all five airborne Dash phases, and immediate jump or slide during recovery. The tests exercise 30 and 60 Hz physics separately from the fixed-rate video captures.

Separate real-time runs used the Linux Compatibility renderer on Intel UHD 630 at 720 × 1280 with VSync off. Each measured about eight seconds after warmup, with five rolls at maximum difficulty including one Dash cancellation. The course was cleared and collision restricted to the roof for these timing runs. Obstacle contacts were tested separately with normal collision masks.

| FPS cap | Average FPS | Median frame | 95th percentile | 99th percentile |
| ---: | ---: | ---: | ---: | ---: |
| 30 | 30.00 | 33.33 ms | 33.70 ms | 34.12 ms |
| 60 | 60.00 | 16.66 ms | 16.89 ms | 17.34 ms |

Physical Android performance and touch feel remain unverified.

## Files and repeatable checks

- `tools/build_flow_roll.gd` bakes `assets/animations/flow_roll.res` from the existing hero. The original roll library and model remain unchanged.
- `features/player/runner.gd`, `movement_config.gd` and `default_movement.tres` control the turn and collision timing.
- `features/player/runner_animation.gd`, `features/catcher/catcher.gd` and `features/camera/follow_camera.gd` handle playback, pursuit and framing.
- `tests/air_roll_test.gd` checks the movement. `tools/review_roll_comparison.gd` records PNGs and frame data under `.godot/roll_polish/`.

Run from the project root. The capture commands require a graphical display.

```sh
godot --headless --script tools/build_flow_roll.gd
godot --headless --fixed-fps 60 --script tests/air_roll_test.gd
godot --fixed-fps 60 --resolution 360x640 --script tools/review_roll_comparison.gd -- review
godot --fixed-fps 30 --resolution 360x640 --script tools/review_roll_comparison.gd -- review
```
