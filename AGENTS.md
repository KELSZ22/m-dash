# M-Dash — Agent Instructions

## Product vision
Build an original, offline-first, portrait 3D arcade runner for Android, inspired by the responsiveness of classic endless runners and the visual culture of Manila. The first mode, Raid, is a fictional rooftop obstacle-course challenge with exaggerated arcade movement, not a simulation of crime, real-world escape or rooftop traversal. Use original characters, environments and branding.

## Technology and environment
- Godot 4.8 Standard, typed GDScript, Compatibility renderer.
- Windows, VS Code, Godot Tools extension, Codex, Git.
- Blender and GLB/glTF for optimized 3D assets.
- Target development hardware: Core i5 9th generation, 16 GB RAM, Intel UHD 630 (assumed).
- Android SDK, compatible JDK and Godot export templates when deployment begins. Verify version requirements then.
- No backend, network dependency, paid AI API or additional engine for MVP.

## Agent workflow
Inspect project.godot, existing scenes and git status before changing files. Preserve existing user work. Explain the plan and implement one small milestone at a time. Do not install dependencies, download assets, overwrite unrelated files or commit without approval. Use placeholders until assets are approved. Never embed credentials. Report files changed, tests actually run, failures and next steps. Do not claim visual or device tests that were not performed.

## Architecture
Use feature-based folders and reusable scenes. Keep scripts with their owning feature. Prefer composition, typed signals and Resources over global managers. Use autoloads sparingly for persistent services.

```text
project.godot
AGENTS.md
assets/{models,textures,animations,audio}/
core/{input,save,scene_management,pooling}/
features/{player,camera,parkour,stances,loadout,inventory,shop,scoring}/
modes/raid/
world/{chunks,obstacles}/
ui/{hud,menus,results}/
resources/
tests/
```

Preserve the existing raid_mode.tscn until its relocation and references can be updated safely. Use snake_case file names and variables, PascalCase class names, typed parameters and return values. Keep root scene transforms at identity. Separate gameplay logic from visuals and UI.

## Core runner
- Automatic forward movement, responsive third-person camera, three lanes initially.
- Keyboard controls for desktop testing and swipe gestures for mobile.
- CharacterBody3D, collision shapes and physics-process movement.
- Explicit player states for running, airborne, sliding and ability activation.
- Reusable, fictional rooftop course chunks with clearly readable arcade obstacles.
- Deterministic seeded generation where useful; validate playable obstacle sequences.
- Score, distance, restart and pause. No real-world evasion or dangerous stunt instructions.

## Parkour identity
Stances are equipped movement styles with distinct animations and balanced scoring modifiers. Abilities are separate unlockable arcade actions. Start with Rookie, Freestyler and Acrobat stances, subject to designer approval. Candidate abilities: Air Spin (style score), Air Boost (fictional midair effect), Flow Shield (one virtual collision), Phantom Dash (magical effect), Time Shift and Combo Surge. Use three loadout slots eventually; begin with one ability for the prototype.

Represent each ability with a custom Resource containing stable ID, display name, icon, animation key, energy cost, cooldown, unlock cost and score modifier. Separate ability configuration from execution. Validate activation conditions and cooldowns; prevent duplicate activation and conflicting states. Use AnimationTree when appropriate; placeholder animations are acceptable initially.

## Progression and economy
Award virtual coins and experience for completed arcade challenges. Allow ordinary play to unlock all gameplay abilities. Use transparent fixed prices, no loot boxes, real-money purchases or manipulative retention mechanics in MVP. Store inventory, equipped stance, loadout, settings and high scores locally using versioned saves under user://. Validate save data, handle missing or corrupt files and use safe defaults.

## UI and performance
Portrait base viewport 720x1280, responsive Control layouts, touch-friendly controls, readable HUD and pause/restart. Test different aspect ratios. Aim for stable 30 FPS on budget Android hardware and optional 60 FPS on capable devices; these are targets, not guarantees. Use low-poly assets, shared materials, texture atlases, limited lights and shadows, object pooling where profiling supports it, bounded active chunks and no unbounded per-frame allocations. Profile before optimizing. Keep the initial download size modest (target under 150 MB, subject to testing).

## Implementation milestones
1. Foundation: inspect project, establish folders, input actions and runnable main scene.
2. Graybox: one fictional course, placeholder character, automatic movement, camera, keyboard/swipe controls, collisions and restart.
3. Runner loop: reusable chunks, bounded spawning, scoring, pause and results.
4. Parkour: one ability, state transitions, cooldown, flow combo and HUD feedback.
5. Progression: stance/loadout Resources, virtual shop and persistent saves.
6. Art: original optimized character, animations, Manila-inspired fictional scenery, sound and UI polish.
7. Android: export configuration, physical device tests, profiling and accessibility review.

Do not implement later milestones before the current milestone is accepted. Do not add multiplayer, cloud saves, advertising or additional modes without approval.

## Testing and acceptance
Use headless Godot checks with the actual installed executable (console variant on Windows where useful). Verify scene loading, script parsing, input, state transitions, ability cooldowns, score calculation, save round trips and chunk cleanup. Add automated tests for pure logic; ask before adding a testing framework. Manually verify camera, animations, collisions, portrait layout and mobile controls in the editor and on a physical Android device. A milestone is complete only when its acceptance criteria are met or outstanding checks are explicitly reported.

## First task
Inspect the current project and propose the smallest runnable graybox foundation. Preserve the existing scene and settings unless changes are necessary and explained. Provide a short implementation plan, then implement only the approved scope. Use simple primitive meshes; do not generate final art yet.
