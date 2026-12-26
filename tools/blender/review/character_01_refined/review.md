# Character 01 · Phase 7.4.1

Awaiting visual approval. The [original BLEND](../../sources/character_01.blend) and [original GLB](../../../../assets/models/characters/character_01.glb) remain in place as backups. Both SHA-256 hashes matched the pre-refinement values.

[Before and after](before_after.png) · [Front](front.png) · [Side](side.png) · [Back](back.png) · [Three-quarter](three_quarter.png) · [Face](face.png) · [Concept](../../../../assets/references/character_01.png)

## Diagnosis

The old 768 × 1080 full-body frame gave the eyes and fingers very little screen space. Enlarging it accentuated edge steps. In the comparison, both GLBs share a 1920 × 1920 camera frame and soft area lights. The original on the left still has abrupt patches across the sleeves, face and trousers. The previous generator varied the color of each polygon and used mostly flat normals. The coarse jaw outline and twisted sleeve sections contributed to the silhouette. The model uses vertex colors without image textures, so texture resolution was not a factor. The comparison does not isolate the user's viewport anti-aliasing settings.

## Changes

- Projected the lids, brows and mouth onto the face, built concentric iris and pupil loops, and tapered the chin. Preserved the neutral expression and angular hair clumps.
- Smoothed the cheeks, neck, hands and cloth panels. Kept sharp transitions at creases and applied small bevels to the buckle, pocket edges, waistband and wristbands.
- Joined each wrist to its palm, shaped the fingertips, and made the collar continuous. Moved the cream shoulder stripe onto sleeve faces to avoid intersections.
- Reshaped the jacket hem, elbow folds and gathered trouser cuffs. Added a sling slider, zipper pull, shoe collar, and rounded transitions at the toe and sole.

## Checks

| Measurement | Original | Refined |
| --- | ---: | ---: |
| Triangles | 5,976 | 10,928 |
| GLB bytes | 437,016 | 383,644 |
| Shared materials | 1 | 1 |
| Height in meters | 1.79978 | 1.79978 |

Blender 5.3.1 reopened the editable source with 125 mesh objects, identity transforms and no mesh validation corrections. The reimported GLB had zero degenerate triangles and no unassigned faces. Godot 4.8 loaded it headlessly with Compatibility selected, one surface and 8,803 vertex colors for 8,803 vertices. The material used vertex color as albedo. See [measurements](validation.json).

The source uses selective smoothing and sharp edges. Imported smooth flags differ because the GLB carries explicit normals. The previews use CPU Cycles, adaptive sampling up to 16 samples, a Blackman-Harris reconstruction filter and denoising.

## Limits

The facial features use shallow layered geometry. The cloth folds are broader and more rounded than the painted reference. The hair, clothes, fingers and accessories retain overlapping parts. A neutral pose cannot establish clearance during movement. No rigging, deformation tests, Godot visual tests or device profiling were performed.

## Rebuild

Run from the repository root. Keep the original GLB for the comparison. The default command replaces only the refined generated outputs. Append `-- --draft` for a separate low-resolution draft directory.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/blender/refine_character_01.py
```
