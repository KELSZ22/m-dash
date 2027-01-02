# Mithi · Tondo daylight study

[Open the editable Blender scene](../../../tools/blender/sources/mithi.blend) · [Find a building by name](house_index.png)

![Tindahan ni Nena at the corner of the residential street](03_street.png)

A yellow corner house with a sea-green gable anchors the main street. Its neighbors step down to a single-storey blue porch and up to a red three-storey home with a water tank. The street turns past the produce stalls toward a bakery. The layout is fictional.

## Godot integration

Press **F5** to play Raid. Open [the fixed Mithi scene](../../../world/vertical/mithi.tscn) and press **F6** to inspect the authored block from the portrait camera. The fixed scene has 271 placements sharing 45 meshes.

| Live Raid | Fixed neighborhood |
| --- | --- |
| [Opening](live/opening.png) · [Chase](live/handoff.png) | [Portrait](godot/portrait.png) |
| [Residential](live/residential_roll.png) · [Dense](live/dense_roll.png) | [Street](godot/street.png) |
| [Commercial](live/commercial_roll.png) · [Industrial](live/industrial_roll.png) · [Elevated](live/elevated_roll.png) | [Aerial](godot/aerial.png) |

Raid reuses the Mithi mesh library in the existing 12-lot stream. Selected homes sit above additional floors to bring the upper stories into view. Street-facing elevations are fitted to each plot, including shorter depths under crossings. Side balconies face out over the streets. The original Dalisay playable buildings, service meshes, collision shapes and course schedule remain in place.

The [exporter](../../../tools/blender/mithi/export_raid.py) reads the saved Blender file and writes [the block](../../../assets/models/mithi/mithi.glb) and [Raid extensions](../../../assets/models/mithi/mithi_details.glb). It reduces small details and packs color, roughness and metallic values into two textures. The extensions use the block’s atlas at runtime. Blender normal maps and Cycles lighting stay in the art source. Godot uses the existing daylight environment. The fixed scene captures use 4× MSAA in the review viewport only.

The 720 × 1280 live captures ran on Intel UHD 630 with Godot 4.8 Compatibility. The capture reached 2,199 m and 68 lot recycles. A separate 150-frame opening sample averaged 12.50 ms per frame compared with 11.90 ms before the change. Reported video memory rose from 73.0 to 104.4 MiB. The sample excludes display presentation and uses one final readback. Android performance remains untested.

### Refresh the Godot assets and pictures

Run the Blender export from the project root. Let Godot import the two GLBs with their supplied import settings before running the review commands. This project's unrelated character source requires a configured Blender path for a full editor import. For this check, a temporary Godot project imported only the two GLBs at the same relative paths and supplied their import cache to the main project.

```sh
blender -b --factory-startup tools/blender/sources/mithi.blend --python-exit-code 1 -P tools/blender/mithi/export_raid.py
godot --headless --fixed-fps 60 --script tests/city_stream_test.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_mithi.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_city_stream.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_city_stream.gd -- --profile
```

## Eight Blender review views

| Cycles render | What to inspect |
| --- | --- |
| [Wide bird’s-eye](01_birdseye.png) | Roof coverage, service courts, setbacks and the street junction |
| [Isometric](02_isometric.png) | The relationship between the pitched roofs, terraces and planted corners |
| [Street level](03_street.png) | Shop lettering, residential scale, traffic and utility lines |
| [Rooftop level](04_rooftops.png) | Laundry in the foreground, ribbed sheets, treetops and distant homes |
| [Architectural close-up](05_detail.png) | The tiled counter, scalloped awning, metal grille and balcony |
| [Front elevation](06_front.png) | Rosas, Bughaw and Nena at one scale |
| [Side elevation](07_side.png) | Nena and Amihan facing opposite streets |
| [Portrait 9∶16](08_portrait.png) | The corner roof and side street in a tall frame |

The landscape images are 2304 × 1296. The portrait is 1440 × 2560. The elevations isolate the indicated houses in their actual places, with a neutral ground and the same sun. The [building index](house_index.png) is a separate 3200 × 2000 Blender render.

## Edit or reuse a house

The 32 named collection assets share mesh data. The three foreground collections contain 67 house placements, seven apartment placements and three shops. Another 128 placements extend the background. The design origins are at the center of the front wall at ground level. Local −Y faces the street. One unit equals one metre.

* To reuse one house, choose **File → Append**, enter `mithi.blend → Collection` and select a name from the index. Use **Link** to keep the source connected.
* To change every copy, find the corresponding **Designs** subcollection under groups 01–03 in the Outliner. The master collections are excluded from the view layer to avoid showing all the originals at the origin. Enable one design in isolation for editing. Keep the other masters excluded.
* To change a single placement, make that collection instance real and make the meshes you need to change single-user first.
* Groups 04–08 hold the roof sheets, facade modules, rooftop equipment, street kit and plants. Group 07 also contains the placed street scene. The background, daylight, cameras and finish samples occupy groups 09–12.

The 69 material assets include ten packed maps for five finishes. Each finish has one combined color variation and roughness map plus a tangent-space normal map. UVs repeat at a three-metre scale. The glass is reflective and opaque. The lettering is mesh geometry.

## Review limits

The supplied text arrived without separate reference images. The brief and the project's earlier Dalisay and Sampayan renders informed this version. Direct matching to those missing references remains open.

These are static exterior models. Window interiors, distant buildings, foliage and parked vehicles are simplified. Repeated designs are easiest to see in the far rows. Tight party walls can conceal or intersect neighboring trim. The UVs intentionally overlap for tiling. Mobile rendering cost and lightmap UVs have not been evaluated.

## Reproduce the review

Run from the project root with Blender 5.3.1. The render script uses the saved scene, sets the aspect ratio and mist distance for each camera, and isolates the elevation subjects. Add shot numbers after `--` to select views. The commands replace the corresponding review images.

```sh
blender -b --factory-startup tools/blender/sources/mithi.blend --python-exit-code 1 -P tools/blender/mithi/render.py
blender -b --factory-startup tools/blender/sources/mithi.blend --python-exit-code 1 -P tools/blender/mithi/catalog.py
blender -b --factory-startup tools/blender/sources/mithi.blend --python-exit-code 1 -P tools/blender/mithi/check.py -- renders append
```

The [build script](../../../tools/blender/mithi/build.py) recreates the source from a fixed address list. Running it overwrites `tools/blender/sources/mithi.blend`, so save artist edits separately first. Rebuilding uses the installed Linux fonts DejaVu Sans Condensed Bold and Liberation Serif Bold Italic. Opening the saved scene and rendering the review views require no external font or texture files.
