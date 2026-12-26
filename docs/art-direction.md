# M-Dash art direction

Phase 7.2 defines the visual standards for Raid. The official style is **vector-inspired stylized low-poly 3D**. Build scenes from silhouettes, broad solid colors and deliberate changes of plane. A player looking down the three lanes should see the approaching obstacle, the opening and the runner's pose before noticing the skyline.

## Design language

- **Shape.** Repeat a diagonal cut at different scales, from a jacket hem to a rooftop canopy. Keep one long edge intact beside each cut so the form stays easy to recognize in motion.
- **Light.** Use a warm key against cooler shade. Borrow subtle influence from Arcane through expressive brows, sculpted cheek planes and selective color shifts in shadow. Invent the cast, costumes, symbols and architecture for M-Dash.
- **Surface.** Let large areas of uninterrupted color carry the design. Use flat shading by default. Smooth a surface only where a hard edge would interrupt a face, limb or curved prop.
- **Composition.** Leave quiet space behind the runner's head and above approaching hazards. Concentrate neighborhood detail along the sides of the portrait frame.

## Character 01 · Pambahay

The [approved Pambahay concept](../assets/references/character_01_pambahay.png) defines the default outfit. Use a white sando with a bound scoop neck, navy knee-length shorts with two pale stripes down each outer seam, and bare feet. Keep the same dark swept locks, angular brows, brown eyes and warm skin tone across skins. Retain the red jacket, cream hoodie, sling, cargo pants and sneakers as the [streetwear cosmetic](../assets/models/characters/character_01_refined.glb) for a future unlock.

For this character, target approximately 8,400 triangles with a ceiling of 12,000, one to three shared materials and a 1.80 m neutral A-pose. These character-specific targets supersede the earlier prototype budget. Use vertex colors for the binding and stripes. Preserve the angular hair silhouette and soften the shading across cheeks, limbs and large cloth panels.

## Example frame

On a slate roof, the white sando separates the runner from the skyline. The stripes on the shorts make the leg positions easy to follow. Ahead, an orange hurdle has a clear top edge against an empty stretch of roof. Beyond the outer parapet, staggered awnings and water tanks fade into blue-gray blocks.

## Review order

1. Check the runner and obstacle silhouettes as solid shapes at gameplay scale.
2. Review a grayscale frame from the chase camera. Identify the open lane and the movement each hazard asks for.
3. Restore color and compare the standard and neon roofs in motion. Check that accents remain distinct under both lighting schemes.
4. Review the GLB in Godot Compatibility at 720 × 1280 and a taller phone ratio. Record visual issues separately from measured performance.

## Working guides

Use [character design](character-design.md) for proportions and pose, [environment design](environment-design.md) for course composition, [color palette](color-palette.md) for color roles and [asset standards](asset-standards.md) for the Blender-to-Godot handoff.
