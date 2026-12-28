# Raid hero

[Right watch and bare left wrist](wrists.png) · [Compare the run poses](comparison.png) · [Check six poses](poses.png) · [Opening](opening.png) · [Chase camera](chase.png)

The packed character keeps the Athlete skeleton and its 22 binds. Outfit uses 5,800 triangles and a 1024 × 1024 color atlas. The remaining 200 triangles form one smartwatch on the runner’s right wrist. The left wrist is bare. In a front view, the runner’s right wrist appears on the viewer’s left.

`tools/blender/hero_smartwatch.py` builds the strap, case, side button and a 128 × 128 dial texture. The display shows a fixed 10:08. The equipped stance sets the glow color in Godot. All watch vertices follow `Forearm.R` so the case stays rigid as the fist turns.

## Rebuild

Run from the repository root with Blender 5.3.1 and Godot 4.8. The Blender step reads the full-resolution `HeroOptimized` mesh from `../optimized.blend` and uses the Athlete rest pose from `../../raid_runner/raid_runner.blend`. The fit landmarks assume this character's unposed proportions. Save any hand edits separately before rebuilding, which replaces this folder's BLEND and GLB.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/blender/refine_main_character_hero.py
godot --headless --path . --script tools/blender/import_main_character_hero.gd -- refined
```

The second command replaces `assets/models/characters/main_character_hero.scn`. Keep the `-- refined` argument to select this GLB. The importer without arguments uses the earlier GLB in the parent folder.

## Checks

```sh
godot --headless --path . --script tests/hero_mesh_test.gd
godot --headless --path . --fixed-fps 60 --script tests/loadout_test.gd
godot --headless --path . --fixed-fps 60 --script tests/runner_animation_test.gd
godot --headless --path . --fixed-fps 60 --script tests/obstacle_recovery_test.gd
```

The mesh check compares bone weights across texture seams, looks for open edges and checks the right forearm binding. The loadout test checks the dial color and texture after equipping a stance. The motion tests check floor clearance, slide height and recovery. Hair can briefly overlap the beam during the overhead hit. The recovery test allows up to 12 cm of overlap after recoil. Review the close-up and the chase view on a physical Android device before approving mobile appearance and performance.
