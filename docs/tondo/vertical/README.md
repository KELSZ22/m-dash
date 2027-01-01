# M-Dash · Sampaguita

**One fictional Raid neighborhood for visual approval** · [Watch the 10.9 second Godot run](sampaguita.mp4) · [Open the Blender source](../../../tools/blender/sources/vertical/sampaguita.blend)

The block ends at 158 m. Open [vertical_neighborhood.tscn](../../../modes/raid/vertical_neighborhood.tscn) and press **F6**. F5 still runs the existing Raid session. Review runs use the default loadout and leave saved progression alone.

Use **A / D** to change lanes, **W** or **Space** to jump, **S** to slide and **F** for Phantom Dash. The precision crossing uses the existing HUD cues. **R** restarts. The other four crossings play automatically and grant no precision bonus.

## 01 · Neighborhood

![Blender overview of the fictional block](01_neighborhood.png)

[Inspect the market, apartments and corner shops up close](01_detail.png). The overview omits the distant skyline so the limits of the prototype are visible.

## 02 · Side elevation

![Six separate street-to-roof buildings, isolated in Blender](02_elevation.png)

The six playable buildings are shown in their original positions with neighboring blocks hidden. Roof heights range from 9.9 to 17.5 scene units. Two transitions rise and three descend. The street is scenery at ground level.

## 03 · Building collection

![Twelve individual Blender modules](03_collection.png)

## 04 · Street level

![Sari-sari storefront, laundry, jeepney, tricycle and utility lines](04_street.png)

## 05–07 · Godot gameplay

| 05 · Sprint | 06 · Phantom Dash | 07 · Cinematic Air Roll |
|---|---|---|
| ![Sprint](05_sprint_uphill.png) | ![Dash](06_dash.png) | ![Roll](07_air_roll.png) |

[Downhill sprint](05_sprint.png) · [Early hang](early_hang.png) · [Pull-up](early_pull.png) · [Sprint recovery](early_sprint.png) · [Miss](miss_fall.png) · [Catcher warning](miss_warning.png)

The recording samples the live Godot viewport at 20 frames per second with fixed 60 Hz simulation. The capture script sends gameplay commands. The Raid camera, collision solver, animations and HUD produce the frames.

## 08 · Geometry

![Unpainted Blender geometry with lighting and shadows](08_geometry.png)

## 09 · Collision and gameplay

<img src="09_collision.png" width="360" alt="Godot diagnostic view of separated building solids, services and five sampled crossings">

Blue volumes show the six building colliders. Orange volumes mark the contact areas of stairwells, condensers and the overhead shutter. Mint dots sample automatic transfers. Gold dots sample the precision crossing. The diagnostic camera draws these samples only in the review tool. No solid spans the gaps.

## Architecture audit

The previous stream advanced fixed 20-unit rows along one axis. Rectangular deck colliders supplied the floor and facades followed them. Opening a gap moved every subsequent row to the same new height. Pool recycling repeated the arrangement. The movement and recovery code assumed every lane was centered on world X zero. The camera tracked the resulting common floor.

- [Blender generation](../../../tools/blender/generate_vertical.py) creates 35 reusable meshes, including 19 building designs. It checks rotated building footprints for overlap before writing 158 placements. The [kit](../../../assets/models/vertical/district.glb) shares a paint atlas. The [placement file](../../../assets/models/vertical/district.json) contains the layout and dimensions.
- [District assembly](../../../world/vertical/district.gd) instances that kit and groups repeated street and skyline elements into spatial batches. The six playable structures have full-height simplified solids. Background lots, visual projections and street furniture stay outside the physics model.
- [Neighborhood logic](../../../world/vertical/neighborhood.gd) maps architectural services to existing obstacle responses and selects the roof sequence. [Building links](../../../world/vertical/building_link.gd) validate both edges, lateral clearance, allowed elevation changes and the precision drop. Each actor samples its own progress. The catcher retains independent sensing, choices, collision and recovery.
- Runner, recovery, vault, catcher and course scripts now support relative lane centers. Existing streamed rows retain a zero offset. The precision challenge is gated by live Dash availability. An unavailable Dash gives an automatic crossing without the precision reward. The character and animation assets are unchanged.

## Verification and limits

The [prototype test](../../../tests/vertical_neighborhood_test.gd) covers all six contacts for both characters at 30 and 60 physics ticks per second, all three precision outcomes, cooldown fallback, service clearance, animation selection, blocked links and invalid landing heights. The original recovery suite covers the full 100 m rule. The remaining block after the precision miss is shorter than that recovery interval.

The previews use Blender Cycles and Godot 4.8 Compatibility on Intel UHD 630. They demonstrate the authored block only. Device performance, physical Android controls, manual editor play and the five-stage endless generator remain outside this review.

### Reproduce from the project root

The Blender generation command rebuilds the editable source, GLB and layout. Preserve any manual revisions before regenerating. Import the GLB into Godot after generation.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/generate_vertical.py
blender -b tools/blender/sources/vertical/sampaguita.blend --python-exit-code 1 -P tools/blender/render_vertical.py
godot --headless --fixed-fps 60 --script tests/vertical_neighborhood_test.gd
godot --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script tools/review_vertical.gd -- --record
godot --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script tools/review_vertical.gd -- --early
godot --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script tools/review_vertical.gd -- --miss
blender -b --factory-startup --python-exit-code 1 -P tools/blender/encode_building_review.py -- --vertical
```
