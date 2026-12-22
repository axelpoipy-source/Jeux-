#!/usr/bin/env python3
"""Répare le petit dôme de « colonie », cassé là où les deux moitiés du décor se rejoignent.

Moitié gauche d'origine (colonie_0), moitié droite reprise du premier dôme à sa taille ; les panneaux solaires restent
devant. Déjà appliqué à bruts/cinematique/colonie.png ; à refaire si cinematique_pl.py assemble de nouveau ce décor.
Usage : python3 outils/pixellab/raccord_colonie.py, puis integrer_cinematique.py
"""
import os

import numpy as np
from PIL import Image
B = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bruts', 'cinematique', '')
c=np.asarray(Image.open(B+'colonie.png').convert('RGB')).copy(); a=np.asarray(Image.open(B+'colonie_0.png').convert('RGB')); o=c.copy()
C,D=552,620; G=489
lum=a.astype(int).sum(2)/3
arc={}
for x in range(G,C+1):
    ys=[y for y in range(330,406) if lum[y,x]>150]
    arc[x]=ys[0] if ys else 406
for x in range(G+2,C): arc[x]=min(arc[x],arc[x-1]) if arc[x]>arc[x-1]+0 else arc[x]
# moitié droite : celle du premier dôme (centre 150, bord 235), réduite à la taille du petit
C1,D1,T1,BAS=150,234,min(y for y in range(300,340) if lum[y,150]>150),405
T=arc[C]
arc1={}
for x in range(C1,D1+1):
    ys=[y for y in range(T1-2,BAS) if lum[y,x]>150]; arc1[x]=ys[0] if ys else BAS
    if x>C1: arc1[x]=max(arc1[x],arc1[x-1]) if arc1[x]-arc1[x-1]<25 else arc1[x]
def bord(y): return 612-(y-408)*0.55       # bord gauche des panneaux solaires
for x in range(G,D+1):
    s=x if x<=C else round(C-(x-C)*(C-G)/(D-C))
    s1=min(D1,round(C1+(x-C)*(D1-C1)/(D-C)))
    for y in range(T-2,436):
        if y>=408 and x>=bord(y)-1 and y<431: continue
        if y>=431 and x>560: continue
        if x<=C or y>BAS:
            if y>=arc[s]: o[y,x]=a[y,s]
        else:
            y1=round(BAS-(BAS-y)*(BAS-T1)/(BAS-T))
            if y1>=arc1[s1]: o[y,x]=a[y1,s1]
Image.fromarray(o).save(B + 'colonie.png')
