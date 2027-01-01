"""The weapons of the player classes, large, for the owner to look at: options/models/58-weapons.png.
Run: blender --background --factory-startup --python art/models/weapons.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gear import *

reset()
ms = []
for t, fn, y, turn, k in (("Long Sword", long_sword, 1.3, 24, 1.0), ("Sword Shield", knight_shield, 3.6, -16, 1.5), ("Long Bow", long_bow, 3.9, 0, 1.0), ("War Hammer", war_hammer, 2.3, -20, 0.95), ("Tower Shield", tower_shield, 3.6, -16, 1.35),
                          ("Ember Root", ember_root, 4.0, 10, 1.0), ("Raw Crystal", raw_crystal, 3.9, 10, 1.0), ("Horned Skull", horned_skull, 4.0, -14, 1.0), ("Storm Claw", storm_claw, 4.1, 10, 1.0)):
    m = Model(t)
    with m["Item"].at((0, y, 0), (0, turn, 0), k):
        fn(m["Item"])
    if "Shield" in t:
        m["Stand"].path([(0, 0.2, 0.4), (0, y, 0.4)], 0.12, "iron", 6)
    ms.append(m)
sheet("58-weapons", ms, spacing=4.5, size=(3000, 1000), ground="blue_d", wide=1.6, label=0.38, turn=0)
