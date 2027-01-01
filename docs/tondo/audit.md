# Tondo — Urban Origins | Environment review 02

**Status** • Phases 1 and 2, proposed art direction. The game still runs the existing Raid roofs. The design images are original concept illustrations. The five files in `baseline/` are frames from the **current** Godot game. No asset from an external reference is included.

[Visual review board](urban_origins.pdf) · [Composition study](compositions.png) · [Architecture study](architecture.png)

[First review for comparison](review_01/urban_origins.pdf) · [Illustration prompts](concept_prompts.md)

### Revision 02

The bakery, Tindahan ni Luz and the repair shop replace the skyline as the visual anchors. Alternate close upper balconies and setbacks along the sides. A short downward glimpse of the court or shop row can mark a height change. Reserve the harbor for rare distant accents. Keep the warm light and slate lanes.

The artwork establishes mood and visual density. In playable geometry keep the sightline open beyond ordinary roofs, even where the illustration compresses a background apartment into the vanishing point. Keep the three-lane launch plate and real hazard shapes. Leave the landing face clear through the entire recovery pose. Stage shops below or beside the deck. The people in the illustrations establish scale and suggest community activity, with no crowd system proposed.

## What the existing game needs

Audit of `1cd5a1a` on `feature/the-raid`. Godot 4.8 Standard, Compatibility renderer, Jolt. The launch scene is `modes/raid/session.tscn`, which extends `main.tscn` with the opening roof and camera. Keep the opening, restart and side-view shots in the review loop. The fixed course and root Raid scene are not the streamed course.

| Source | Observed contract |
| --- | --- |
| `world/chunks/course_profile.gd`, `chunk.tscn`, `chunk.gd` | 20 m modules, 8 m wide, deck top at local Y = 0, travel toward −Z. Lane centers at X = −2.5, 0 and 2.5 m. Normal entry and exit at Z = +10 and −10 m, hazard row at −8 m. One 8 × 0.6 × 20 m box supports the normal roof. |
| `features/player/runner.tscn`, `default_movement.tres`, `features/difficulty/` | Standing box 0.7 × 1.8 × 0.6 m, slide box 0.7 × 1.02 × 1.75 m. Course speed 14 to 25 m/s. Dash peaks at 1.7×, up to 42.5 m/s. One full module passes in 0.80 s at the ordinary cap and about 0.47 s at peak Dash speed. |
| `world/obstacles/` | Hurdle 2.1 × 0.85 × 0.8 m, overhead beam 2.1 × 2.2 × 1 m with a 1.05 m opening, wall 2.1 × 3 × 1 m. Keep shapes, metadata, perfect-jump zones and collision responses with their existing owners. |
| `features/catcher/`, `world/chunks/course_stream.gd` | Runner layer/mask 4/3, catcher 8/19, lookahead 0/18. Floor uses bit value 1. Shared hazards use 2 and retired hazards can stay solid to the hidden catcher on 16. Coins and ramp approach sense 4. Scenery gets no collision or triggers. Keep the separate player and trailing cleanup cursors. |
| `features/camera/portrait_chase.tres`, `chase_profile.gd`, `follow_camera.gd` | Base portrait 720 × 1280, vertical FOV 75°, follow distance 2.72 m, height 1.99 m, tilt 16.5°. The warning shot widens and the roll moves sideways. The camera sweep tests solids only. Check visual meshes against the actual camera, especially on tall screens. |
| `modes/raid/main.tscn`, `world/chunks/default_course.tres` | One directional light, blue sky and ambient fill. Two roof variants with primitive decks, bright rails and glass towers. The ramp adds its own district MultiMesh and facades. No existing Tondo kit in the model library. |

## Conflicts to resolve before integration

1. **Deck scaling affects everything underneath it.** `Chunk._set_length()` rescales and offsets each entire roof scene. The source becomes 10 m long and the destination 14 m. A facade parented under the roof would compress to 50% or 70% depth. Keep a scalable deck layer and a separate, unscaled decoration sibling under each chunk. Fit end caps to the active footprint. Remove duplicate placeholder towers from the Tondo visual variants only. Leave both gameplay bodies, recovery marker and the ramp's visual termination intact.
2. **Roof selection consumes gameplay randomness.** `RoutePlanner.next()` draws the existing roof choice from the same generator used for hazards. Its ramp draws already use a separate generator. Preserve the existing draws and roof slots. Seed a separate cosmetic generator from course seed, logical row number and stage. Never seed by pool index, frame count or local Z. Compare lane, hazard, speed and ramp traces against the baseline before and after enabling scenery.
3. **The current pool instantiates every roof variant in every chunk.** Keep the eight-slot minimum and horizon calculation in `CourseStream.start()`. Avoid multiplying that cost by the number of new buildings. Use a small preloaded mesh library, fixed side slots and shared MultiMeshes for repeat details. Rebind on populate. Clear unused slots on recycling. Respect the existing 1,000 m origin shift and vertical lift. Handle the opening roof separately because `raid_opening.gd` also instantiates a roof directly.
4. **A mandatory gap can outlive Dash availability.** The live gate validates Dash when cutting the roof. It does not reserve the ability until the cue. See the reproduction below. A new visual kit cannot by itself guarantee a fair interaction.
5. **Old references disagree about the outfit.** `docs/color-palette.md` describes a teal jacket. The current scene uses the white sando, dark shorts and bare feet. Use the live model and silhouette for contrast checks. Neither the model nor its skeleton needs to change.

### Confirmed Dash conflict

I reproduced this on the existing scene at 30 and 60 physics ticks/s in a temporary headless probe with saves disabled. Set preview distance to 10,000 m, clear the staged rows, and mark chunk 2 as a candidate with the middle authored drop. Begin with the default loadout and full energy. When the validated ramp opens, activate Flow Shield. Attempt Phantom Dash with about 0.72 s left on the cue clock.

| Physics rate | Dash eligible at opening | Shield accepted | Energy at attempt | Dash accepted | Player failures |
| --- | --- | --- | --- | --- | --- |
| 30 Hz | Yes | Yes | 68.73 | No | 1 |
| 60 Hz | Yes | Yes | 68.87 | No | 1 |

The cost is 30 energy. The active ability check in `ParkourController.can_activate()` rejects the second action. This is separate from a player intentionally mistiming the jump. **Proposed change for approval** • Keep the existing preflight gate and ordinary-roof fallback. During a committed approach, reserve the equipped Dash and its cost. Clearly indicate unavailable conflicting actions before they consume energy. Release the reservation on activation, cancellation of the connector, resolution or reset. Check early Dash expiry, manual cancellation and loadout changes as separate cases. Never auto-trigger Dash or grant success. Keep the three existing outcomes, score and warning rules. No ability behavior changed in this review.

## Proposed blockout contract

Use the existing row as the gameplay authority. A cosmetic descriptor would hold a stable ID, compatible row kinds, entry and exit planes, surface footprint, stage weights, side clearances, landing compatibility and an optional skyline group. Derive the descriptor after gameplay validation. Update both halves when a pending ramp actually opens.

| Family | Eligible existing variant | Visual acceptance |
| --- | --- | --- |
| Standard / decorative | Ordinary full roof, including an unopened candidate | Continuous flat lanes. Side gardens and tanks stay outside the deck. |
| Jump / slide / combined / lane change | Existing approved row masks and free lane | Low orange bar, violet underside or tall red face stays distinct. No decorative lookalikes. |
| Vertical / launch | Live ramp, validated destination and ability gate | No side rail, wire, canopy or shadow crossing the void. All three lanes end at the same lip. |
| Recovery | Trimmed lower landing | Preserve mint edge, readable top and quiet front face throughout hang, pull and landing. |
| District transition | Ordinary connector within Tondo | Change one layer at a time. Avoid simultaneous palette and density shifts during a ramp or recovery. |

The current gap is authored at 16 game metres with drops of 2.5, 3.1 or 3.7 m. Keep the established scripted motion and independent catcher arc. The scenery must accommodate the camera and these abstract dimensions. No map data or real building connections are needed.

### Files and handoff after approval

Follow `docs/asset-standards.md`. Keep editable .blend files in `tools/blender/sources/tondo/` under the existing import exclusion. Store repeatable builders under `tools/blender/`. Use `assets/models/environments/tondo/` for approved GLBs, `assets/textures/tondo/` for an optional shared sign atlas and `world/chunks/` for owning scenes and config. Use corner pivots for building bays, identity scene roots, metres, +Y up and −Z travel. Check normals, bounds, UVs, vertex colors, material surfaces and independent reimport. Use opaque shared materials first. Keep world decor free of gameplay scripts and colliders.

### Next review

After art approval, stage a single fictional residential sequence with primitive side masses, one ordinary connector, a representative obstacle row and one validated ramp pair. Compare the unmodified course seed 7403 at normal and capped speed. Check the two adjacent seams, startup, retry, lane silhouettes, obstacle recognition in grayscale, warning pullback, passage under a beam, Air Roll, early recovery, miss and capture. Review 720 × 1280 and 720 × 1600. Request blockout acceptance before detailed asset work.

For later profiling, extend the existing debug-only difficulty overlay. Show logical row, seed, chosen variant, connector type, landing availability, validation outcome, pool occupancy, live colliders, visible geometry, draw calls, frame time, memory and camera obstruction. Compare an empty deck with the densest populated stage on the same device and seed. Record sustained median, p95 and worst frame times, peak memory and a recycle trace. Budget 33.3 ms at 30 FPS and 16.7 ms at 60 FPS as targets only.

## Evidence from the existing game

Ran Godot 4.8 stable `6b1d9928d` with `--headless --fixed-fps 60 --script tests/<name>_test.gd`. Foundation, ramp obstacle, ramp sequence, ramp cinema and independent catcher passed. The last three exercise both 30 and 60 Hz internally. The obstacle suite also checks 20,000 planned rows. The separate Shield probe above exposed a case outside those checks.

Recorded staged Raid play with the existing `tools/review_ramps.gd` logic, changing only the frame dump destination in temporary copies. Inspected frames extracted from the AVI files. These are desktop reference shots at 360 × 640, Compatibility renderer, Intel UHD 630. Godot Movie Maker reported the following averages. Encoding and forced output rates make these unsuitable for predicting mobile FPS.

| Scenario | Movie output | Frames | CPU render | GPU render |
| --- | --- | --- | --- | --- |
| Dash, perfect roll and landing | 60 FPS | 384 | 0.65 ms | 1.39 ms |
| Early jump and recovery | 30 FPS | 210 | 0.68 ms | 1.32 ms |
| Extreme pace, two misses and capture | 60 FPS | 417 | 0.71 ms | 1.43 ms |

Godot warned that the temporary recording volume had under 8 GiB free. All three recordings finalized. No connected Android device was listed by ADB. Blender 5.3.1 is installed. No production geometry, Tondo runtime shots, device performance results or final art approvals are implied.

## Desktop cost snapshot

A separate on-screen sample used the default course seed, no saved profile, no debug overlay and a single move toward the first safe lane. Recorded on the first frame after 10 m of travel at each starting tier. The 360 × 640 window and fixed rendering rate are for comparison with a future blockout.

| Start distance | Speed | Chunks | Course descendants | Active collision objects | Tree-visible geometry | Frame draws | Frame primitives | Static memory |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 m | 14 m/s | 8 | 560 | 33 | 81 | 104 | 10,860 | 120.25 MiB |
| 10,000 m | 25 m/s | 8 | 560 | 41 | 88 | 110 | 10,944 | 120.24 MiB |

The collision count includes monitoring areas and bodies with a nonzero layer under Course. Tree visibility includes geometry outside the frustum. Draws and primitives cover the whole frame. Memory is Godot static usage, not total process or graphics memory. These are two individual samples, not limits or sustained rates. Recheck the same points on-device before setting any production geometry budgets.
