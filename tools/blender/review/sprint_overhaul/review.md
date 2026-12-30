# Sprint speed and camera overhaul

[Comparison video](sprint_comparison.mp4) · [Still](comparison.jpg)

Recorded in Godot 4.8 at 360×640 on course seed 7403, seven seconds after the opening.

| | A. Original | B. Faster, old camera | C. Final |
|---|---|---|---|
| Speed | 10 m/s | 14 m/s | 14 m/s |
| Distance in 7 s | 70 m | 98 m | 98 m |
| Lane change | 0.35 s | 0.33 s | 0.33 s |
| Stride cycles per second | 2.08 | 2.16 | 2.36 |
| Metres per cycle | 4.8 | 6.5 | 5.9 |
| Camera height / distance | 2.18 / 2.75 m | 2.32 / 2.75 m | 1.99 / 2.72 m |
| Vertical FOV | 75° | 76.8° | 75° |
| Time between rows | 2.0 s | 1.43 s | 1.43 s |

## Tuning

- Target speed at the start line: `speed` in `features/player/default_movement.tres`.
- `starting_speed`, `acceleration`, `maximum_speed` and the `milestones` curve: `features/difficulty/default_difficulty.tres`.
- Camera: `features/camera/portrait_chase.tres`.

## Sprint lab

Start a debug build with `godot -- --sprint-lab`. Add `--difficulty-at=5000` to start further along.

- `[` and `]` select a setting, `-` and `=` adjust it.
- `F4` switches between the defaults and your tuned values.
- `Backspace` resets, `F3` hides the panel.

Tuned values last for the session, including restarts. Lab runs do not save records. Release builds ignore the flag.
