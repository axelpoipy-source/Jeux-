"""Les petits navires de la fenêtre du port et de l'arbre, d'après leurs modèles : assets/lisse/ui/marine/<navire>.lisse.
godot … -s outils/lisse/rendus.gd -- 0 1 navire_barque,navire_triere,… 256 puis python outils/lisse/icones_navires.py"""
import os
from PIL import Image

A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/lisse")
for n in "barque triere marchand cogue nef caraque galion vapeur".split():
    f = f"{A}/objets/navire_{n}.lisse"
    im = Image.open(f).convert("RGBA")
    im.thumbnail((124, 122), Image.LANCZOS)
    o = Image.new("RGBA", (128, 128))
    o.paste(im, ((128 - im.width) // 2, 126 - im.height))
    o.save(f"{A}/ui/marine/{n}.lisse", "WEBP", quality=90)
    os.remove(f)
