"""Bake a single in-place action on the existing rig with background Blender."""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_recovery import export, key, run_contact

# Frame numbers at 30 Hz, sampled at 60 Hz. Match the run strike at both
# boundaries. The right wrist sweeps back through the contact beat, while
# the left arm opens and the silhouette banks into the side kick.
VAULT = [
    run_contact(0),
    key(1.2, .77, 26, (.11, -.38, .39, 64), (-.11, .06, .12, 0),
        (16, 82, -64, 74), twist=6),
    key(2.4, .65, 37, (.13, -.10, .29, 38), (-.12, -.22, .14, 23),
        (-24, 71, -19, 65)),
    key(4.8, 1.04, 43, (.18, .27, .93, 2), (-.12, -.47, .34, 58),
        (-52, 58, 31, 42), twist=-12, bank=-6),
    key(6.5, 1.29, 54, (.37, .42, 1.26, -7), (-.02, -.18, .81, 45),
        (-32, 61, 20, 30), twist=-15, bank=-26, wrist=(.37, .62, 1.04, .55)),
    key(7.6, 1.36, 71, (.59, .52, 1.36, -13), (.16, .14, 1.12, 14),
        (32, 39, 6, 18), twist=-8, bank=-48, wrist=(.43, .53, .93, 1)),
    key(9, 1.36, 80, (.65, .57, 1.43, -18), (.36, .32, 1.19, -5),
        (65, 23, -15, 19), twist=-4, bank=-56, wrist=(.42, .23, .916, 1)),
    key(10, 1.38, 71, (.56, .63, 1.39, -14), (.31, .51, 1.18, -10),
        (75, 18, -52, 29), twist=6, bank=-43, wrist=(.43, .04, 1.05, .8)),
    key(12, 1.29, 38, (.24, .67, 1.10, -15), (.02, .65, 1.03, -12),
        (15, 41, -71, 45), twist=14, bank=-13),
    key(13.6, .92, 29, (.13, .49, .45, -9), (-.12, .01, .38, 16),
        (-30, 66, -32, 83), twist=-5, bank=-4),
    key(14.5, .74, 34, (.12, .27, .12, 0), (-.12, -.24, .30, 45),
        (-57, 70, 12, 80), twist=-10),
    key(15.6, .65, 39, (.11, -.06, .13, 9), (-.11, -.29, .31, 59),
        (-33, 62, 7, 76), twist=-5),
    key(17, .76, 26, (.11, -.39, .24, 47), (-.11, .12, .28, 14),
        (15, 86, -52, 73), twist=5),
    run_contact(18),
]
export('speed_vault', [('speed_vault', 0, VAULT)], contact_side='.R')
