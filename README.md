# M-Dash rooftops

Run the project with F5 in Godot 4.8 Standard. Raid starts automatically on a seeded endless course. The original preview remains available separately.

## Ownership and conventions

- Compose reusable scenes in modes/raid/main.tscn. Keep scene roots at identity and place instances in their parent scene.
- Keep typed GDScript beside its owning scene in features, ui or world. Use core for shared infrastructure and resources for shared data.
- Use snake_case for files, functions and variables, PascalCase for classes and nodes, and UPPER_SNAKE_CASE for constants.
- Use tabs, explicit parameter and return types, typed signals and Resources. Keep visuals and UI separate from gameplay.
- Keep imported art and audio in assets. Put headless checks in tests.

## Input

Use A/D or left/right to switch lanes, W/up/Space to jump, S/down to slide and R to restart. On touchscreens swipe in the corresponding direction. Tap Restart after collision. In procedural Raid press E, F or Q for slots 1, 2 or 3, or tap the corresponding HUD button. X or Cancel ends the current ability. Escape remains reserved.

## Arcade abilities

Select Parkour in modes/raid/main.tscn. Drag three distinct resources from features/parkour/abilities into Slot One, Slot Two and Slot Three. Empty slots are allowed. The fixed Phase 2 scene retains its original controls.

| Ability | Energy | Cooldown | Effect |
| --- | ---: | ---: | --- |
| Air Spin (E) | 15 | 2 s | Finish a 0.32 s aerial spin for 100 base style |
| Phantom Dash (F) | 30 | 5 s | Phase through hazards at 1.7x forward speed for 0.55 s |
| Flow Shield (Q) | 35 | 8 s | Absorb one hazard within 4 s |
| Air Boost | 20 | 3 s | Apply one upward pulse in midair |
| Time Shift | 25 | 6 s | Reduce forward speed to 45% for 2.5 s |
| Combo Surge | 25 | 6 s | Double coin style for 3 s |

Only one effect runs at a time. Activation spends energy and starts the cooldown. Energy regenerates at 8 per second to 100. Cancellation keeps the cooldown and cost. Already applied impulses and protected contacts finish naturally. Air abilities end early without completion points on landing. Starting an ability while sliding or stopped is blocked.

Coins grant 5 base style and completed abilities grant 50 before modifiers. Each award increases the multiplier to a maximum of 10x. Three seconds without an award clears the combo. Restart clears the session.

To add an ability, create a ParkourAbility resource with a unique ID, timing, cost, animation key and an AbilityEffect resource. For custom behavior subclass AbilityEffect and override begin and finish. Store mutable state per runner. Connect to ParkourController.activated and ended for animation playback.

## Procedural rooftops

Follow gold coins for a clear lane through each row. Red walls block a lane, orange hurdles can be jumped and purple beams can be passed by sliding. Coin totals reset on restart.

Select Course in modes/raid/main.tscn to change course_seed (default 7403). Replay with the same seed, profile, physics rate, movement settings and Godot version. In world/chunks/default_course.tres, tune how frequently the route turns and how often a second obstacle appears. The ramp reaches full difficulty after 24 rows. The runner speed stays constant.

Each of eight pooled 20 m sections owns its roof variants, two slots per hazard type and three coin triggers. Roof variants must be visual Node3D scenes centered on the shared 8 by 20 m deck. Keep 2.5 m lane spacing and the supplied collider dimensions. The planner reserves a clear lane, checks adjacent transitions using forward and lateral speed and allows 0.45 s for reaction plus two physics ticks. The first row is 12 m from spawn. Reconfigure movement before starting a run. Raid shifts the origin every 1000 m.

For another mode, attach world/chunks/course_stream.gd to a Node3D, call start with the movement resource and lane spacing, then call advance with the runner's local Z each physics tick. Connect coin_collected to handle pickups. When shifting coordinates, call rebase with the same Z shift as the runner and camera.

## Fixed course regression

Open modes/raid/fixed_course.tscn and press F6 for the original 90 m test.

Move to either side before the red wall, jump the orange hurdle, slide under the purple beam and return to center before the last walls. Cross the green stripe to finish. At default speed, start a jump or slide about four meters before the obstacle.

Edit features/player/default_movement.tres in the Inspector to tune speed, lateral speed, jump speed, gravity and slide duration. The fixed course assumes 2.5 m lane spacing. Retest clearance and timing after tuning. Physics layers 1, 2 and 3 represent floor, hazards and runner respectively. Keep Course/Obstacles children ordered from start to finish for camera visibility.

## Verification

Run the Godot 4.8 console executable from the project root with each argument set below.

- `--headless --script res://tests/foundation_test.gd`
- `--headless --fixed-fps 60 --script res://tests/runner_test.gd`
- `--headless --fixed-fps 60 --script res://tests/world_test.gd`
- `--headless --fixed-fps 60 --script res://tests/parkour_test.gd`
- `--headless --quit-after 180`

Check framing at 9:16 and 9:20. Verify that the camera follows changes smoothly, obstacles remain readable and the restart button responds. Check swipes on a physical Android device when a build is available.
