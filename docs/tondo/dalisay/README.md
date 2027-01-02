# Dalisay · Tondo art review

**Dalisay is live in Raid.** Press F5 to start the regular session. The fixed review scene below remains available separately with F6.

## Live gameplay

| [Opening handoff](live/handoff.png) | [Residential](live/residential.png) | [Dense](live/dense_roll.png) |
| --- | --- | --- |
| ![Opening](live/handoff.png) | ![Residential](live/residential.png) | ![Roll](live/dense_roll.png) |

[Intro](live/opening.png) · [Commercial](live/commercial.png) · [Rooftop](live/rooftop.png) · [Industrial](live/industrial.png) · [Elevated](live/elevated.png)

The live chase starts 2.82 m behind the runner and 1.89 m above the roof, with a vertical field of view of 66°. The opening handoff places the runner’s head about 44% down the screen. Jump, roll and pursuit shots still adjust the framing.

The upper right shows distance, wallet balance and the energy shared by all three skills. Phantom Dash spends 30 of 100 points. The [tall portrait capture](live/dash_tall.png) shows the first point returning during the dash. Open [Pause](live/pause_tall.png) with the top-left button or Escape to resume, edit the loadout or restart. The side camera option appears in debug builds only. Skill buttons show keyboard shortcuts on desktop and energy costs on mobile.

The live session keeps the existing seeded addresses, distances, collision shapes and obstacle schedules. The street rows use the six approved models and two taller gallery variants. The [playable shells](../../../tools/blender/sources/raid_shells.blend) use Dalisay facade modules fitted to the existing larger roofs. The [shell GLB](../../../assets/models/dalisay/raid_shells.glb) carries UVs and geometry. Godot supplies the shared material from the original kit, so the shell GLB viewed alone is untextured. The district uses the study's daylight with a longer fog range for the skyline. The center roof areas remain wider and clearer than those in the study.

The live Godot capture reached 2,199 m with 68 lot recycles. Gameplay frames after the opening used 164–205 draw calls. A separate 150-frame moving sample at 720 × 1280 on Intel UHD 630 averaged 13.43 ms with directional shadows and 9.38 ms without them. The default sample reported 126.0 MiB static memory and 73.0 MiB video memory. These measurements cover only the opening roofs, with fixed simulation steps, warmup and one final readback. They exclude display presentation. Android remains untested.

The headless stream test exercised both 30 and 60 Hz, including a 10,000 m start, origin shifts, pickups, independent pursuit, textured street views and a constant 12-lot pool. The HUD test covers both 720 × 1280 and 720 × 1600, including simulated touch input, skill cooldowns, energy, pause and loadout access.

## Original fixed study

![Godot cinematic view from above the shop](11_cinematic.png)

## Compare the same block from three heights

| View | What to look for |
| --- | --- |
| [Portrait chase camera](10_portrait.png) | The existing runner is on the Rehas roof. The shop sits higher, with a visible street to the right. The near rail competes with the silhouette. |
| [Godot overview](13_godot.png) | Compare the two frontages, utility lines, trees and skyline against the tighter framing above. |
| [Street level](09_street.png) | The sign, awning, counter and balcony belong to the same building shown from above. |
| [Full block](05_block.png) and [closer aerial](05_aerial.png) | The outer rows reveal the limits of the finite set and the recurrence of the six designs. |
| [Isometric](06_isometric.png) and [clay](12_clay.png) | Check the setbacks, projections and shadows independently of the color palette. |
| [Front](07_front.png) and [side](08_side.png) | Orthographic studies of the west frontage with intervening scenery hidden. |

![Blender rooftop study](05_aerial.png)

The daytime references guided the scale changes, warm concrete, rust-red iron, cobalt tanks, overhead wires and pockets of greenery. The two street fronts turn toward each other. Retail sits below apartments, and the ground can be seen between the roofs. There are no lane markings or launch ramps.

The references still have more irregular infill, finer foliage, more varied close-up wear and a deeper skyline. Repetition shows most in the outer rows and stair towers. The six models are exterior shells. The simplified street vehicles are static and there are no pedestrians. The rainy reflections, glowing evening interiors and sunset lighting remain outside this daylight study. Godot's direct lighting produces less contact shading than Cycles. The portrait test samples an existing animation in place without the HUD. It does not establish readability in motion.

## Art library

![Six buildings in collection order](01_houses.png)

| Top row | Bottom row |
| --- | --- |
| Lila · single-storey porch and offset gable | Sela · striped sari-sari shop and two residential galleries |
| Sampaloc · two-storey balcony and projecting wing | Pinto · four residential levels and a raised stair tower |
| Rehas · grilled windows, fins and roof room | Talyer · workshop shutters, roof monitors and vents |

[Facade modules](02_modules.png) · [Roof equipment and props](03_rooftops.png) · [Finish samples](04_finishes.png)

The Blender file contains 299 linked placements, including 76 buildings from these six designs and 44 distant tower instances. The **Dalisay** collection holds the composition. Enable **Kit** to edit the shared meshes and **Collision proxies** to see simplified solids. Each mesh uses reusable face UVs. The two packed 2048 × 1536 maps carry base color and roughness/metalness. Corrugation and trim use geometry. The four street assets from Sampaguita retain their own palette.

## Course audit before integration

- [Session](../../../modes/raid/session.tscn) uses the Compatibility renderer, a 720 × 1280 portrait viewport and [CityStream](../../../world/vertical/city_stream.gd). It recycles 12 lots and originally combined the Ilaya and Avenues libraries. The street bands and full-height facades already exist.
- [CityPlan](../../../world/vertical/city_plan.gd) chooses 7–9 m ordinary gaps and 16 m precision gaps after the opening. It bounds ordinary height changes to 0.65–2.5 m. [Ilaya](../../../assets/models/ilaya/ilaya.json) includes decks around 11 m wide and up to 25 m deep. [CityLot](../../../world/vertical/city_lot.gd) models each main roof with a single box and positions service hazards on lane centers. Large clear surfaces dominate the [old dense view](../vertical/live/dense.png).
- [Ilaya's shader](../../../world/vertical/ilaya.gdshader) overrides the surfaces with palette color and shared grain, with specular lighting disabled. This reduces the distinction between plaster, glazing and metal. The new study uses the GLB finishes directly.
- The original [runner](../../../features/player/runner.tscn) uses a 0.7 × 1.8 × 0.6 m standing box. The [portrait profile](../../../features/camera/portrait_chase.tres) starts at 2.72 m distance, 1.99 m height, 16.5° downward tilt and 75° vertical field of view. Both resources are used unchanged.
- The runner's movement states, contextual actions, independent catcher decisions, 100 m recovery and Phantom Dash recovery remain in Raid. Only the two focus shells instantiate static proxies in this study. Seven art annotations describe possible arcade categories. They have no controls, routes, timing or gameplay handlers.

## Rebuild and inspect

Open [the Blender source](../../../tools/blender/sources/dalisay.blend) for art review, or run [the Godot scene](../../../features/world/prototypes/dalisay.tscn) with F6. Godot instantiates the district when the scene runs. The [GLB](../../../assets/models/dalisay/dalisay.glb) contains the reusable meshes laid out for inspection. The [manifest](../../../assets/models/dalisay/dalisay.json) places them in the district.

Run from the project root. The Blender command rewrites the generated study files, including the blend. Save manual edits separately before regenerating. The [layout script](../../../tools/blender/dalisay/barrio.py) records the authored addresses and roof groups. Blender X, Y, Z map to Godot X, −Z, Y respectively.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/dalisay/build.py -- --export --block --plates --props
blender -b --factory-startup --python-exit-code 1 -P tools/blender/dalisay/raid_shells.py
godot --headless --import
godot --headless --fixed-fps 60 --script tests/city_stream_test.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_city_stream.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_city_stream.gd -- --profile
godot --headless --fixed-fps 60 --script tools/review_dalisay.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_dalisay.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_dalisay.gd -- --profile
```

## Fixed study verification

Blender 5.3.1 produced the Cycles renders. Reopening the saved file verified all linked placements against the manifest, UV layers and nonzero face areas on the six buildings, and three packed textures. The exporter warned about using the first sampler for a combined texture. The GLB includes both base color and packed material properties. An isolated Godot import initially looked for Raid's absent main scene. Repeating that import without the main-scene setting in the temporary project succeeded.

Godot 4.8 headless validation checked mesh loading, all seven annotations, a floor ray at the runner's 9 m roof mark and camera framing. Existing camera, independent catcher, catcher recovery and city stream tests exited successfully. The stream exercised both 30 and 60 Hz. The three Godot PNGs came from the actual Compatibility renderer on Intel UHD 630 under Linux.

| Static capture | Draw calls | Reported primitives |
| --- | ---: | ---: |
| Portrait, 720 × 1280 | 220 | 542,870 |
| Cinematic, 1536 × 960 | 322 | 771,504 |
| Overview, 1536 × 960 | 373 | 980,240 |

The stationary portrait benchmark averaged **14.56 ms** over 60 forced draws with one final readback. Disabling directional shadows in a separate measurement reduced this to **8.64 ms** and 88 calls. Godot reported 113.7 MiB static memory and 48.3 MiB video memory for the loaded review process. These counters can overlap. The measurements exclude simulation and display presentation. No Android build, physical-device test, touch test or sustained gameplay benchmark was performed.
