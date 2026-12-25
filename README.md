# M-Dash foundation

Run the project with F5 in Godot 4.8 Standard. The static preview shows an orange cube on a platform. Remove the Preview instance when replacing it with gameplay.

## Ownership and conventions

- Compose reusable scenes in modes/raid/main.tscn. Keep scene roots at identity and place instances in their parent scene.
- Keep typed GDScript beside its owning scene in features, ui or world. Use core for shared infrastructure and resources for shared data.
- Use snake_case for files, functions and variables, PascalCase for classes and nodes, and UPPER_SNAKE_CASE for constants.
- Use tabs, explicit parameter and return types, typed signals and Resources. Keep visuals and UI separate from gameplay.
- Keep imported art and audio in assets. Put headless checks in tests.

## Input

The Input Map reserves A/D or left/right for lanes, W/up/Space for jump, S/down for slide, E for ability, Escape for pause and R for restart. These physical keys have no gameplay handlers yet.

## Verification

Run the Godot console executable from the project root with
`--headless --script res://tests/foundation_test.gd`.
For a startup smoke test use `--headless --quit-after 3`.
Check the preview visually at 9:16 and 9:20 in the editor.
