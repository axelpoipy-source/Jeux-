import sys, time
import numpy as np
from humain import *
from glb import ecrire
from gestes import tous
t0 = time.time()
m, os_ = construire(FEMME if len(sys.argv) > 2 else HOMME)
print(len(m["v"]), len(m["f"]), time.time() - t0)
ecrire(sys.argv[1], {"argile": m}, os_, tous())
