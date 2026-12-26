# Asset standards

Use Blender 5.3.1 and its bundled Python API (`bpy`) for repeatable generation. Keep editable BLEND sources and export GLB for Godot 4.8 Standard with the Compatibility renderer.

## File ownership

| Purpose | Path convention |
| --- | --- |
| Generator | `tools/blender/generate_<asset_id>.py` |
| Integration fixtures | `tools/blender/test_assets/` |
| Proposed editable source location | `tools/blender/sources/<asset_id>.blend` |
| Approved runtime model | `assets/models/<category>/<asset_id>.glb` |
| Optional texture atlas | `assets/textures/<asset_id>.png` |

Use stable snake_case IDs across files. The existing `tools/blender/.gdignore` keeps sources and fixtures outside Godot's import scan. Keep hand edits in a separate source revision before regenerating. Never point a test export at production.

## Geometry and materials

- Target **3,000–6,000 triangles per complete character**, including visible clothing, hair and accessories. Count the evaluated, triangulated export in a clean scene. Record the total for each outfit.
- Work in meters. Place the runner origin between the soles at ground level. Use a consistent grid corner for building modules. Apply mesh scale and rotation before rigging. Check identity root transforms, +Y up and runner facing −Z in Godot.
- Prefer one shared opaque material with vertex colors. Assign solid colors per face corner at sharp boundaries. Export the active color attribute as `COLOR_0`. Keep the base tint white and verify that Godot uses vertex color as albedo. Inspect seams and imported vertex counts after splitting normals or colors.
- Add a texture only when geometry and vertex colors cannot convey a readable detail, such as a painted sign. Share a small atlas across variants. Avoid transparent layers and unique materials for color swaps.
- Keep gameplay collisions in their owning Godot scenes. Align visual edges with the existing shapes. Exclude construction meshes, cameras and lights from runtime exports.

## Repeatable checks

Start each generator from a clean scene. Give parts stable names, expose dimensions as parameters and record the seed for any variation. Save the BLEND, export the GLB, then reopen each independently. Fail the background process on missing geometry, missing materials or an empty output.

The Phase 7.1 smoke test rebuilds only the two humanoid fixtures. Run from the repository root when regeneration is intended.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/blender/generate_humanoid.py
```

The fixture checks the material assigned to each of 11 meshes across both formats. It uses three materials. Its cube construction is for file verification only.

For production review, compare scale, normals, colors and deformation in Godot against Blender. Record GLB size, triangles, material surfaces and frame time with representative active chunks. Profile on integrated graphics and budget Android hardware. Aim for stable 30 FPS, with 60 FPS optional on capable devices. A successful export alone supplies no device performance evidence.
