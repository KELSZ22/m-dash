# Front Flip stunt

One new, free ability with stable ID `front_flip`. Existing ability IDs, saved
loadouts, the default three abilities, the character model and running posture
are preserved.

## Use

1. Open **Loadout**, select **Front Flip** for E, F or Q, and press **Apply**.
   Applying a loadout starts a new run as before.
2. Jump with Space/W/Up or swipe up.
3. Activate the equipped slot early in the jump using its key or touch button.

The HUD says **Early air / 15**. The stunt costs 15 energy, has a 2.5-second
cooldown and lasts 0.52 seconds. Completion awards 150 style points before stance
and combo modifiers. There is no coin purchase or automatic default-slot change.

## Implementation

- `features/parkour/abilities/front_flip.tres`: configuration and existing neutral
  effect Resource. The effect grants no boost, collision protection or root motion.
- `tools/build_runner_animations.gd` and `assets/animations/runner_motion.tres`:
  one non-looping FrontFlip clip. Authored drive/tuck/open poses rotate forward
  around the pelvis, completing exactly 360 degrees. Root transforms stay fixed.
- `features/player/runner_animation.gd`: an additional AnimationTree state and
  presentation-only stunt start/end hooks. Clip speed matches the ability timer;
  airborne locomotion and Land/Run take over when it ends.
- `features/parkour/ability_visual.gd`: connects ability signals to presentation.
  The ring effect stays hidden for this stunt so the rotating body is readable.
  Existing Air Spin keeps its original effect.
- `features/parkour/parkour_ability.gd` and `parkour_controller.gd`: optional minimum
  airtime validation. A floor ray and existing jump velocity/gravity estimate time
  until landing. Front Flip requires 0.60 seconds and rejects late activation
  before spending energy or starting cooldown. Other abilities keep zero minimum.
  This estimate assumes the current flat roof directly below; an unexpected early
  landing cancels the stunt without a completion award.
- `features/loadout/loadout_manager.gd`, `ui/menus/loadout_menu.gd` and
  `ui/hud/ability_hud.gd`: free catalog entry, activation hint and slot feedback.
- `tests/front_flip_test.gd`: winding and actual gameplay integration checks.
  `tests/economy_test.gd` now expects four free abilities and seven legacy grants.
- `tools/review_front_flip.gd`: real controller-driven side and portrait captures
  under the ignored `.godot/front_flip_review/` folder. It writes no player save.

The CharacterBody3D keeps its existing forward motion, jumping, lane input and
standing collision box during the stunt. The animated tuck grants no smaller
hitbox. Abilities remain exclusive; sliding blocks activation. Pause freezes the
timer and playback. Cancel/early landing abort without style points; cooldown is
retained. Game-over cancels gameplay effects and holds the current pose. Restart
creates fresh clocks and restores the saved loadout.

## Verification

Godot 4.8 stable console, Windows, Compatibility renderer / Intel UHD 630:

- Passed `front_flip_test.gd`: one forward turn, free equip/save round trip,
  keyboard and synthetic touchscreen input, activation timing, energy, cooldown,
  exclusivity, inverted pose, movement/lane continuity, pause/resume, completion
  score, cancellation, landing, stop and restart.
- Passed `runner_animation_test.gd`, including all ten clips, run posture and
  floor/slide geometry checks. The sampled flip geometry remains above the
  character-local floor plane even before adding jump displacement.
- Passed foundation, runner, parkour, loadout, economy and world tests. World
  validated 20,000 planned rows and traversed 1,200 rows with bounded node count
  and memory. One Jolt job-queue saturation warning occurred during the parallel
  regression run; the world suite completed successfully.
- Ran the rendered gameplay review and inspected side/portrait captures of
  drive, tuck, inversion, opening and recovery. No interactive editor or physical
  Android test was performed. The original open hand shape remains unchanged.

No dependencies, downloads, commits or project setting changes were required.
The previous running-posture changes remain included.
