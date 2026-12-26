# Character 01 · Phase 7.4 visual review

[Concept](../../../../assets/references/character_01.png) · [Front](front.png) · [Three-quarter](three_quarter.png) · [Side](side.png) · [Back](back.png) · [Measurements](validation.json)

The four 768 × 1080 studio views show the reimported GLB. The turnaround supplied the proportions and outfit. The arms open into an A-pose for rigging clearance. The model uses the neutral turnaround face without the large portrait's cheek patch.

| Area | Comparison with the approved concept |
| --- | --- |
| Head | Swept dark locks, brown eyes and angled brows carry through. The jaw is squarer and the profile more pointed. The eyes and mouth use layered colored geometry with limited depth. |
| Upper body | The red jacket, cream hood, sleeve stripes, drawcords and dark cuffs follow the main outfit. The folds are more regular and the rear hood is rounder. |
| Sling | The buckle and crossbody direction match the front view. The pouch is more rounded and the strap has fewer seams. |
| Lower body | Side pockets, snaps, gathered ankles, laces and red heel accents are present. The shoes have thicker, straighter soles and simpler side panels. |

## Checks

Blender 5.3.1 reopened 125 editable mesh objects with identity transforms and color attributes. Blender mesh validation required no corrections. The source contains 2,333 flat and 254 smooth faces before triangulation. Imported smooth flags can differ because the GLB stores normals.

The 437,016-byte GLB has one mesh, one primitive, one shared material and COLOR_0. Both files measure 5,976 triangles. The model stands 1.79978 m tall with its origin between the feet. The export has zero degenerate triangles or unassigned faces.

The source uses cross sections around elbows, wrists, knees and ankles. Garments, shoulders, fingers and facial details include separate overlapping pieces. Joining for export preserves those islands. Check attachment, weighting and clipping during future rigging. No deformation, Godot rendering or Android performance tests were performed. Visual approval remains pending.

## Rebuild

Run from the project root. Regeneration replaces the generated BLEND, GLB, renders and JSON. Preserve hand edits separately.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/blender/generate_character_01.py
```
