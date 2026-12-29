import sys
from camp import *
from bete import construire, CERF
from glb import ecrire
D = sys.argv[1]
for k in sys.argv[2:]:
    m = {"foyer": foyer, "abri": abri, "fagot": fagot, "cerf": lambda: {"argile": construire(CERF)[0]}}[k]()
    ecrire(f"{D}/{k}.glb", m); print(k, {a: len(b["f"]) for a, b in m.items()})
