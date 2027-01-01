# M-Dash · Ilaya

**Press F5 to play the live Raid session** · [Watch the 24.5-second live run](stride/raid.mp4) · [Watch the original finite preview](ilaya.mp4) · [Open the editable Blender scene](../../../tools/blender/sources/ilaya.blend)

The [main session](../../../modes/raid/session.tscn) uses Ilaya's lighting, paint and architecture. The original longer first market supports the opening camera and the catcher. The next five playable buildings follow the approved block. Rosal and Habihan have an extra storey to bring the landing roofs closer to the height of the takeoff. After Silangan, the [live stream](../../../world/vertical/city_stream.gd) reuses 12 lots and places fresh [groups of homes](../../../world/vertical/streetscape.gd) around them. Shorter homes sit below each crossing. The existing extra buildings still supply industrial and high-rise variations.

[Compare the first two jumps at half speed](stride/comparison.mp4) · [Earlier live run](live/raid.mp4)

The live opening now passes through heights of 16, 15.3, 17.5, 14.4, 13.8 and 15. Ordinary jumps change height by at most 2.5 scene units. The runner turns toward the landing, tucks at the peak and extends into foot contact. The camera follows the change in roof height and only part of the extra rise. The longer Precision Jump still uses Phantom Dash and its own animation.

| Live opening | First generated crossing | Later district |
| --- | --- | --- |
| ![Opening](stride/opening.png) | ![Handoff at 166 m](stride/handoff.png) | ![Elevated district](stride/elevated_roll.png) |

The live game capture reached 2,199 m and recycled 68 buildings. The video covers the first 315 m. [Residential](stride/residential.png) · [Dense](stride/dense.png) · [Commercial](stride/commercial.png) · [Industrial](stride/industrial.png) · [Elevated](stride/elevated.png)

## Original finite scene

Open [ilaya.tscn](../../../modes/raid/ilaya.tscn) in Godot 4.8 and press **F6**. This preview ends at 158 m and uses an empty save path. The existing controls include A/D for direction, Space for jump, S for slide, F for Phantom Dash and R for restart.

![Market, apartments, side streets and utility roofs at the central intersection](02_market.png)

## The player’s view

These 720×1280 frames come from Godot 4.8 Compatibility on Intel UHD 630. The capture drives the existing runner with game commands. The HUD, animated character, obstacle responses and camera all run in the scene.

| 05 · Sprint | 06 · Phantom Dash | 07 · Scripted Air Roll |
| --- | --- | --- |
| [![Sprint toward the first change of elevation](05_sprint.png)](05_sprint.png) | [![Phantom Dash across the market terrace](06_dash.png)](06_dash.png) | [![Air Roll over the cross street](07_air_roll.png)](07_air_roll.png) |

[Second sprint view approaching the taller market](05_ascent.png) · [Full recording, 218 frames at 20 fps](ilaya.mp4)

The capture checks the camera states Sprint, BuildingDash and AirRoll. Its fixed simulation and forced drawing make the clip suitable for judging motion. Playback speed gives no indication of device frame rate.

## The architecture

### 01 · Modular assets

![Twelve samples of the residential, mixed-use and market kit](01_collection.png)

The [GLB](../../../assets/models/ilaya/ilaya.glb) holds 39 named meshes, including 23 architectural modules, with one material and one shared atlas. The Blender file keeps linked instances, the individual meshes and a separate hidden collection of simple collision proxies. The kit reuses street props, service units and the paint palette from the project's Sampaguita source. Ilaya's buildings and parcel layout were built for this review.

### 02 · Complete block

![The assembled neighborhood with the distant skyline hidden](02_overview.png)

The [layout](../../../assets/models/ilaya/ilaya.json) records 193 placements including 89 three-home groups, 25 apartments, five low frontages and six playable buildings. The overview hides only the distant skyline. The central avenue opens a view of the street between the two busiest blocks.

### 03 · Side elevation

![The six primary buildings and five smaller frontages, isolated in place](03_elevation.png)

In the original finite scene, the main terraces rise and fall through 16, 12, 17.5, 14.4, 9.9 and 15 scene units. The view hides the flanking streets to show what fills the space below the crossings. Each main building has its own full-height collision body. The lower roofs are scenery. The existing stairwell, condenser and overhead shutter assets carry the five active obstacle contacts.

### 04 · Street level

![Shaded shops, window grilles, a tricycle, a jeepney, poles and palms](04_street.png)

### 08 · Geometry only

![Blender clay render of the market and adjacent homes](08_geometry.png)

The Blender views use Cycles. The clay pass overrides the paint material so the corrugated sheets, balconies, projecting bays, window frames and roof extensions can be inspected separately.

## What changed from the previous layouts

The [old deck](../../../world/chunks/tondo/deck.tscn) has a rectangular 8 × 20 surface. The [old stream](../../../world/chunks/course_stream.gd) advances fixed-length chunks and shifts the remaining roofs together after a drop. That made the shared plane persist across multiple addresses.

The [city plan](../../../world/vertical/city_plan.gd) already varies height and lateral position. Its generated addresses leave 7–9 units between ordinary buildings and 16 at a precision event. Before integration the street placement code added 3–7 units before the first side building, further recesses and 1.2–3.8 units between neighbors. The live scene now places side groups using the bounds of projecting wings and fills the spaces below the playable buildings. These are distinct sources of the isolated appearance.

Ilaya keeps the existing timed connections. Lower homes occupy their visual gaps, with a real cross street at the precision event. The three movement coordinates remain internal. The [scene script](../../../world/vertical/ilaya.gd) checks imported frontage bounds against each crossing and allows extra room for the missed-jump animation. The [district assembler](../../../world/vertical/district.gd) keeps the prior kit available to the older preview. Both actors use the same curve on ordinary jumps, each at their own pace.

## Comparison and limits

- **The two side-view references** use high contrast to separate the moving figure, utility obstacles and roof edges. Ilaya uses colored cornices, shadows and height changes in the original portrait camera. The forward view hides parts of the next roof during uphill approaches.
- **The Tondo aerial** informed the short frontages, attached homes, varied roof colors and small extensions. The outer rows here are more regular and the market avenue wider than in the photograph. This is a fictional layout.
- **The stylized street reference** informed shaded shops, warm masonry, rounded corners and atmospheric depth. The Godot view uses banded sunlight, a shared paint atlas and procedural grain. The Cycles stills have softer indirect light. Repeated window designs and simpler distant silhouettes remain visible.

## Verification and reproduction

The prototype and previous finite block both passed runs at 30 and 60 physics ticks per second. Coverage includes both actors landing on all six bodies, perfect, early, missed and cooldown outcomes, ledge recovery, Air Roll, slide and vault. Raising an infill mesh into a crossing failed validation as expected. Separate tests passed for city streaming, independent catcher, catcher recovery, camera, Dash, loadout, economy, vault, ramp cinema, Air Roll and runner animation. The longer recovery test exercises the 100 m rule outside this short preview.

The Blender build validates mesh data and checks the main parcel footprints for overlap. Those checks do not certify every projecting trim or cable. An isolated rebuild produced byte-identical GLB and JSON files. Physical Android tests, touch input, manual editor play and frame-time profiling remain open. Post-integration streaming tests check lower frontage clearance, pool size, rebase behavior, pickup counts and catcher outcomes at both physics rates.

Run the following from the project root. The first command regenerates the editable source and asset files, so preserve manual Blender revisions first. It reads the existing [Sampaguita source](../../../tools/blender/sources/vertical/sampaguita.blend).

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/build_ilaya.py
blender -b tools/blender/sources/ilaya.blend --python-exit-code 1 -P tools/blender/render_ilaya.py
godot --headless --import
godot --headless --fixed-fps 60 --script tests/vertical_neighborhood_test.gd -- --ilaya
godot --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script tools/review_ilaya.gd -- --record
blender -b --factory-startup --python-exit-code 1 -P tools/blender/encode_building_review.py -- --ilaya
```

[Blender builder](../../../tools/blender/build_ilaya.py) · [Blender cameras](../../../tools/blender/render_ilaya.py) · [Godot capture](../../../tools/review_ilaya.gd) · [Test](../../../tests/vertical_neighborhood_test.gd)
