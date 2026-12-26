# M-Dash development progress

## Phase 7.4.3 · Polished Pambahay model awaiting visual approval

Review the [concept comparison](../tools/blender/review/character_01_pambahay_polished/comparison.png) and [geometry report](../tools/blender/review/character_01_pambahay_polished/review.md). The new model has 9,432 triangles and one matte material. The Godot 4.8 headless check passed. Visual approval, deformation testing and device profiling remain outstanding. Phase 7.5 has not begun.

## Phase 7.4.2 · Earlier Pambahay model preserved, unapproved

The [Pambahay concept](../assets/references/character_01_pambahay.png) is approved as the new default. Review the [3D turnaround and technical report](../tools/blender/review/character_01_pambahay/review.md) before rigging. The running game still uses its existing player.

The [generator](../tools/blender/generate_pambahay.py) reuses the refined face, hair and hands. Blender 5.3.1 reopened the [source](../tools/blender/sources/character_01_pambahay.blend) with vertex colors enabled. Godot 4.8 loaded the [GLB](../assets/models/characters/character_01_pambahay.glb) headlessly with 8,524 triangles, one surface and vertex colors on all 6,616 vertices. The refined streetwear BLEND and GLB hashes were unchanged. Streetwear is reserved for a future cosmetic unlock.

## Phase 7.4.1 · Preserved streetwear variant

The refined character remains in a neutral A-pose. Review the [comparison](../tools/blender/review/character_01_refined/before_after.png), [three-quarter view](../tools/blender/review/character_01_refined/three_quarter.png) and [face](../tools/blender/review/character_01_refined/face.png) before approving the design.

The [refinement review](../tools/blender/review/character_01_refined/review.md) and [validation results](../tools/blender/review/character_01_refined/validation.json) record the following checks.

- Blender 5.3.1 reopened the [refined source](../tools/blender/sources/character_01_refined.blend) with 125 mesh objects and identity transforms.
- The [refined GLB](../assets/models/characters/character_01_refined.glb) contains 10,928 triangles, one material and zero degenerate triangles. It measures 1.79978 m tall and occupies 383,644 bytes.
- Godot 4.8 loaded the model headlessly with Compatibility selected. All 8,803 vertices had colors and the material used them for albedo. In-engine appearance and Android performance remain untested.

### File preservation

The current inventory includes both model versions and all six preview images. The original Phase 7.4 source hash now matches `tools/blender/sources/character_01.blend1`. The current `character_01.blend` differs. Retain both files. The original GLB still matches the Phase 7.4 hash.

## Phase 7.5 · Pending explicit visual approval

No rigging or skinning has begun. After approval of the Pambahay model, use its BLEND directly and save separate rigged outputs.

- Create a reusable Blender Python script and document the 25–40 bone humanoid hierarchy. Keep the neutral A-pose as the rest pose.
- Skin the character and paint weights. Check shoulders, elbows, wrists, hips, knees and ankles with temporary poses. Inspect the sando straps, armholes, shorts hems and bare feet for clipping or separation.
- Preserve geometry, colors and materials. Document any necessary intersection corrections.
- Export rigged BLEND and GLB files. Verify rest-pose fidelity, mesh weights, skeleton import and materials in Blender and Godot 4.8. Record Android checks still outstanding.
- Deliver joint deformation previews and a geometry and rigging report. Wait for approval before production animations. Keep gameplay unchanged.
