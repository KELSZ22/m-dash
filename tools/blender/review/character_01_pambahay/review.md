# Character 01 · Pambahay technical review

Phase 7.4.2 uses the [approved concept](../../../../assets/references/character_01_pambahay.png). The 3D model awaits visual approval.

[Front](front.png) · [Side](side.png) · [Back](back.png) · [Three-quarter](three_quarter.png) · [Facial close-up](face.png)

## Asset checks

| Check | Result |
| --- | --- |
| [Blender 5.3.1 source](../../sources/character_01_pambahay.blend) | 182,042 bytes, 69 editable mesh objects, identity transforms, vertex color display |
| [GLB](../../../../assets/models/characters/character_01_pambahay.glb) | 290,484 bytes, one mesh and one shared material |
| Triangles | 8,524, about 1.5% above the 8,400 target and below the 12,000 limit |
| Pose and scale | Neutral A-pose, 1.79974 m tall, soles at ground level |
| Geometry | Blender reopened the source without mesh validation corrections. The GLB had zero degenerate triangles and zero unassigned faces. |
| Godot 4.8 | Headless GLTFDocument load with Compatibility selected. One surface, 6,616 imported vertices, 6,616 colors, vertex color used as albedo. |
| Previews | 1920 × 1920 Cycles renders of the reimported GLB, soft area lights and adaptive sampling |

See [export measurements](validation.json). Godot logged a system certificate store error during startup. Blender reported thumbnail and extension cache write failures and a deprecated world property. Local export, reload and headless checks succeeded.

## Visual review

The generator appends the refined head, hair and hands. It adjusts proportions and skin color for the turnaround, builds the bound white sando, and uses vertex colors for the two stripes on each outer leg. The forearms share wrist loops with the reused palms. The neutral A-pose leaves clearance around the body. The shorts cover the knees and each bare foot has five individually shaped toes.

The cloth folds are softer than in the illustration. The neutral expression uses shallow facial details. Hair, garments and feet include separate overlapping pieces. The checks cover the static model only. Deformation, in-game lighting, Android compatibility on hardware and frame time remain untested.

The refined streetwear source and GLB retain their pre-production hashes. Streetwear remains available as an asset for a future cosmetic unlock. No unlock logic or gameplay changes are included.

## Reproduction

Keep the refined BLEND at its original path. Run from the project root. This replaces the generated Pambahay source, export, preview images and JSON measurements. Preserve hand edits separately.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/blender/generate_pambahay.py
```
