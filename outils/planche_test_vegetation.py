import sys, time
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P
import vegetation_fine as V
from PIL import Image
t0=time.time()
arbres = [
 ("chene", lambda: V.feuillu(P,130,140,11, hauteur_tronc=0.36, ep=9, prof=3, ecart=0.95, ratio=0.6, rayon=17, branches_tronc=2)),
 ("bouleau", lambda: V.feuillu(P,64,120,23, hauteur_tronc=0.55, ep=4.5, prof=3, ecart=0.45, ratio=0.5, rayon=10, montee=0.9,
        ecorce=("pierre_1","pierre_2","ciel_4","ciel_4"), texture="bouleau", feuilles=("vegetation_0","vegetation_1","vegetation_2","vegetation_3","vegetation_4"), branches_tronc=3)),
 ("sapin", lambda: V.conifere(P,76,145,31, etages=10, feuilles=("vegetation_0","vegetation_0","vegetation_1","vegetation_2","vegetation_3"))),
 ("saule", lambda: V.feuillu(P,120,118,41, hauteur_tronc=0.32, ep=8, prof=3, ecart=1.0, ratio=0.6, rayon=15, pleureur=1.8, montee=0.8, n_div=(3,3),
        feuilles=("vegetation_1","vegetation_2","vegetation_3","vegetation_4","sable_3"))),
 ("pommier", lambda: V.feuillu(P,84,76,53, hauteur_tronc=0.3, ep=6, prof=3, ecart=1.1, ratio=0.58, rayon=13, fruits=("fruit_1","fruit_2"), n_fruits=14)),
]
ims=[]
for n,f in arbres:
    im=f(); ims.append(im); im.save("/tmp/%s.png"%n); print(n, im.size, round(time.time()-t0,1))
hum = Image.open("" + os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets") + "/sprites/humain.png").crop((0,0,64,64))
W = sum(i.width for i in ims)+ 20*len(ims)+120; H = max(i.height for i in ims)+40
pl = Image.new("RGBA",(W,H),P["ciel_2"])
sol=H-20
x=20
for im in ims:
    pl.alpha_composite(im,(x, sol-im.height+2)); x+=im.width+20
pl.alpha_composite(hum,(x, sol-64+2))
for xx in range(W):
    for yy in range(sol, H): pl.putpixel((xx,yy), P["terre_2"] if yy>sol+1 else P["vegetation_2"])
pl.save("/tmp/planche.png")
pl.resize((W*2,H*2),Image.NEAREST).save("/tmp/planche_x2.png")
