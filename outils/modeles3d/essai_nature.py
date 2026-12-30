import sys, time
from nature import *
from glb import ecrire
D = sys.argv[1]
quoi = sys.argv[2:] 
L = dict(chene=lambda: feuillu(1), chene2=lambda: feuillu(4, 6.6, n=7000), hetre=lambda: feuillu(7, 8.4, HETRE, ("6d6a62", "9b968a"), .17, 8200, .8, .32),
  sapin=lambda: conifere(1), sapin2=lambda: conifere(5, 7.2), roche1=lambda: rocher(1), roche2=lambda: rocher(2, (.8, .9, .7)), roche3=lambda: rocher(3, (.35, .24, .3), tri=500),
  buisson=lambda: buisson(1), framboisier=lambda: buisson(2, .85, baies="c2202f"), touffe1=lambda: touffe(1, 13, .40, .034, .17, .55), touffe2=lambda: touffe(2, 8, .58, .030, .13, .75), touffe1_loin=lambda: touffe(1, 13, .40, .042, .17, .55, etages=1), touffe2_loin=lambda: touffe(2, 8, .58, .037, .13, .75, etages=1), fleurs1=lambda: fleurs(1), fleurs2=lambda: fleurs(2, "7a6fc0", "e6c04a"))
for k in quoi or L:
    t = time.time(); m = L[k](); ecrire(f"{D}/{k}.glb", m); print(k, {a: len(b["f"]) for a, b in m.items()}, round(time.time() - t, 1))
