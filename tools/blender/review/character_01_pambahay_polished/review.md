# Phase 7.4.3 · Pambahay geometry review

**Awaiting visual approval.** Phase 7.4.2 remains unapproved. SHA-256 checks on its BLEND and GLB matched the values recorded before this pass.

[Reference comparison](comparison.png) · [Front](front.png) · [Three-quarter](three_quarter.png) · [Side](side.png) · [Back](back.png) · [Face](face.png) · [Clay](clay.png) · [Wireframe](wireframe.png)

## What changed

The model uses a new facial mesh with a continuous nose bridge and tip, cheek planes, a tapered jaw and a broader chin base. Curved eye layers, lids and angled brow strips carry the neutral expression. A tapered hair cap and ridged locks replace the previous clumps. The ears, arms and hand components come from the previous source and were reshaped.

Each foot and lower leg now share continuous sections through the heel, instep, ankle, calf and knee. The toes remain separate. The sando has a bound scoop, shaped armholes, oblique folds and an even hem. The shorts meet at a welded center seam and retain two pale stripes on each outer leg. Split normals emphasize selected changes of plane. The material uses vertex colors, 0.96 roughness and a reduced specular level in Blender.

## Technical checks

| Check | Result |
| --- | --- |
| [Editable source](../../sources/character_01_pambahay_polished.blend) | 60 mesh objects, 229,962 bytes, identity transforms, vertex color display |
| [Runtime export](../../../../assets/models/characters/character_01_pambahay_polished.glb) | 565,968 bytes, 9,432 triangles, one mesh, one material |
| Scale | 1.79919 m, soles at ground level, neutral A-pose |
| Source topology | 4,408 quads, no edges with more than two incident faces, no inconsistent winding across two-face edges |
| Blender 5.3.1 | Source reopened without mesh corrections. Reimport found zero degenerate triangles or unassigned faces. |
| Godot 4.8 | Headless GLB load with Compatibility selected. One surface, 14,113 imported vertices, 14,113 colors, vertex color used as albedo. |

See the [per-object topology counts](topology.json) and [export checks](validation.json). The wireframe displays source edges before GLB triangulation. Open boundaries remain on garment openings, shoulder connections and facial overlays. These checks do not establish watertightness, absence of every intersection or deformation quality.

Custom normals and material boundaries can split vertices during export. The previous model had 6,616 imported vertices and a 290,484-byte GLB. Profile the higher vertex count on Android before accepting the trade-off. No device benchmark, rigging, animation or in-game visual test was performed.

## Visual limits

The comparison pairs crops of the supplied illustration with orthographic renders at comparable heights. All model views share studio lighting. The illustrated lighting, perspective and pose are approximate matches. The A-pose opens the arms wider than the concept.

For closer likeness, hand-model the eye sockets, brow junctions, mouth corners and jaw-to-ear transition. The graphic eyes sit above the face and cast a deeper shadow than the painting. Refine the swept crown and nape in profile, sculpt the shoulder and forearm transitions, and shape individual knuckles and toe roots. The cloth folds are broader and more regular than the painted tension lines. The shorts have a visible change of plane across the upper front. A manual pass on the folds and seams would improve these details.

## Rebuild

Keep the Phase 7.4.2 source in place. These commands regenerate only the polished outputs. The comparison uses the supplied reference file and existing renders. Local PowerShell policy blocked running the comparison script as a file, so the sheet was built with the same drawing commands in the shell. Blender reported cache, thumbnail and deprecation warnings. Godot reported a certificate store error during startup. Local asset checks succeeded.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/blender/polish_pambahay.py
./tools/blender/compare_pambahay.ps1
```
