"""Coupe le .pck d'un export web en morceaux de 40 Mo que la page recolle : python3 outils/couper_essai.py dossier"""
import os
import re
import sys
d = sys.argv[1].rstrip('/') + '/'
b=open(d+'index.pck','rb').read(); n=0
for i in range(0,len(b),40_000_000): open(d+f'index.pck.{n}','wb').write(b[i:i+40_000_000]); n+=1
os.remove(d+'index.pck')
h=open(d+'index.html').read()
h=re.sub(r'("index\.pck":)\d+',r'\g<1>%d'%len(b),h)      # la barre de chargement compte sur la vraie taille
j='''<script>(function(){var f=window.fetch.bind(window),N=%d,T=%d;window.fetch=function(u,o){var s=String(u&&u.url||u);if(!/index\\.pck(\\?|$)/.test(s))return f(u,o);var k=0,r=null;var st=new ReadableStream({pull:function(c){function lire(){if(!r){if(k>=N){c.close();return;}return f('index.pck.'+(k++)).then(function(x){if(!x.ok)throw new Error('morceau '+k);r=x.body.getReader();return lire();});}return r.read().then(function(v){if(v.done){r=null;return lire();}c.enqueue(v.value);});}return lire();}});return Promise.resolve(new Response(st,{headers:{'Content-Length':String(T),'Content-Type':'application/octet-stream'}}));};})();</script>'''%(n,len(b))
h=h.replace('<head>','<head>'+j,1); open(d+'index.html','w').write(h); print(n,len(b)/1e6)
