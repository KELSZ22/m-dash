"""Run in background Blender, then bake with import_brace.gd.
Only the new action is exported. The project armature and prior takes stay intact.
"""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_recovery import export, key

# Times in 30 Hz units, solved at 60 Hz. From contact to compression at 4,
# open the arms, catch the weight on a staggered step, then fold into the cut.
# The 30 cm front of the standing box limits wrist reach at the wall.
BRACE = [
    key(0, .81, 7, (.10,-.32,.29,44), (-.10,.06,.12,0), (25,95,-18,95),
        twist=7, wrist=(.19,.22,1.26,.9)),
    key(2, .74, 10, (.12,-.24,.18,30), (-.11,.04,.12,0), (18,100,6,100),
        twist=3, wrist=(.18,.235,1.25,1)),
    key(4, .675, 12, (.13,-.18,.14,12), (-.11,.02,.12,0), (14,106,4,110),
        bank=3, wrist=(.16,.235,1.17,1)),
    key(6.5, .79,-19, (.15,-.16,.20,22), (-.13,.14,.135,-5), (-32,36,4,47),
        twist=-8, bank=-5, wrist=(.60,.06,1.09,.9)),
    key(8, .74,-9, (.14,-.12,.12,0), (-.13,.22,.21,-8), (-43,25,12,39),
        twist=-10, bank=-7, wrist=(.56,.02,.84,.72)),
    key(9.5, .52, 34, (.14,-.13,.13,15), (-.13,.19,.12,0), (-30,32,10,32),
        twist=-15, bank=-12),
    key(11, .63, 27, (.11,-.18,.24,32), (-.11,.16,.12,0), (13,80,-9,76),
        twist=2),
]
export('brace', [('HitBrace', 0, BRACE)])
