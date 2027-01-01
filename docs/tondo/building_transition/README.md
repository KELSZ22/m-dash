# M-Dash · Building Transition

[Watch the Godot preview](building_transition.mp4) · 5.55 seconds · 720 × 1280 · silent

Raid now uses a single fictional neighborhood. The amber house and green apartments face one another across an open court. A level departure roof ends at the building wall. Both characters cross the opening with separate authored motion and confirm contact with the destination roof.

## Blender views

[![Neighborhood from above](neighborhood.png)](neighborhood.png)

[![Departure and destination facades](courtyard.png)](courtyard.png)

Blender 5.3.1 rendered the visible architectural batches and roof footprints exported from the staged Godot session. The review uses Cycles lighting and solid roof colors. The character, interface, distant background, shop lettering and concrete shader appear only in Godot.

## Godot gameplay

These frames use the live Raid scene, physics, ability gate and cameras. The capture script stages a wall and skylight, moves the first transition closer to the start, and places a shutter beyond the destination. Normal play keeps the existing seed, difficulty and spacing.

| Sprint | Approach | Phantom Dash |
| --- | --- | --- |
| ![Service door and skylight](sprint.png) | ![Approach](approach.png) | ![Shoulder view](dash.png) |

| Precision Jump | Air Roll | Touchdown | Sprint recovery |
| --- | --- | --- | --- |
| ![Departure](launch.png) | ![Air Roll](roll.png) | ![Landing](landing.png) | ![Return](return.png) |

| Slightly early | Pull-up | Slower recovery |
| --- | --- | --- |
| ![Hang](hang.png) | ![Pull-up](pull_up.png) | ![Recovery](recovery.png) |

| Missed jump | Second chance |
| --- | --- |
| ![Miss](miss.png) | ![Catcher warning](second_chance.png) |

## Prototype boundaries

- Six roof footprints alternate narrower and wider buildings. Ordinary roofs have narrow open joints and level running surfaces. The substantial elevation changes occur at approved mandatory transitions. Side houses use pitched and flat roofs.
- The existing three movement positions and pickup areas remain active. Painted lanes, visible coin trails, launch geometry and the wedge collider are absent from the neighborhood.
- Stair enclosures and vent shafts use wall collision. Condensers and skylights use the low obstacle response. Shutters use overhead collision. Side additions and scenery outside the playable area are decorative.
- The course validates both roofs, live obstacles, ability availability and recovery anchors before it exposes a gap. A rejected proposal leaves ordinary roofs in place. The catcher uses its own sensor, movement controller and landing contacts.
- Existing resource paths and public ramp signals stay compatible with the animation library and tools. The runtime scene, player and catcher states, and camera contexts use Building Transition terminology.

## Reproduce the review

Run from the project root with an active graphics display. Output goes under `.godot/building_review/`. The video samples every third physics tick. Its playback rate does not measure device performance.

```sh
godot --disable-render-loop --fixed-fps 60 --script tools/review_tondo_city.gd -- --record
godot --disable-render-loop --fixed-fps 60 --script tools/review_tondo_city.gd -- --early
godot --disable-render-loop --fixed-fps 60 --script tools/review_tondo_city.gd -- --miss
blender -b --factory-startup --python tools/blender/render_neighborhood.py
blender -b --factory-startup --python tools/blender/encode_building_review.py
```

The gameplay checks use Godot 4.8 Standard and Jolt. Run the neighborhood test with both the headless and graphics drivers. The graphics driver also exposes the MultiMesh instance transforms for facade checks.

```sh
godot --headless --fixed-fps 60 --script tests/tondo_blockout_test.gd
godot --disable-render-loop --fixed-fps 60 --script tests/tondo_blockout_test.gd
```

Review roof separation, obstacle readability and the recovery camera before increasing the generation scope. Manual editor play, physical Android testing and device profiling remain open.
