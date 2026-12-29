import json,urllib.request,urllib.error
def get(u,h={}):
    r=urllib.request.Request(u,headers={'User-Agent':'Tlio/1.0 (personal reading tracker)',**h})
    try:
        x=urllib.request.urlopen(r,timeout=30);return x.status,dict(x.headers),x.read()
    except urllib.error.HTTPError as e: return e.code,dict(e.headers),e.read()
    except Exception as e: return 0,{},str(e).encode()
O={'Origin':'https://mehdi-f.github.io','Referer':'https://mehdi-f.github.io/'}
P=lambda *a:print('PROBE',*a)
for n,i in (('One Piece',30013),('Gold/Silver',121054),('Frieren',118586),('Berserk',30002),('Red',121017)):
    s,h,b=get(f'https://api.mangabaka.org/v1/source/anilist/{i}',O);P(n,'source',s,h.get('access-control-allow-origin'))
    try: d=json.loads(b)['data'];x=d['series'][0] if 'series' in d else d
    except Exception as e: P(n,'?',b[:200]);continue
    P(n,'id',x.get('id'),'clefs',[k for k in x if 'cover' in k or 'image' in k or 'vol' in k])
    for path in ('images','covers','works','volumes'):
        s,h,b=get(f"https://api.mangabaka.org/v1/series/{x['id']}/{path}?limit=50",O);P(n,path,s,h.get('access-control-allow-origin'),b[:700 if n in('One Piece',) else 260])
s,h,b=get('https://api.mangadex.org/manga?title=One%20Piece&limit=5',O);P('mangadex',s,h.get('access-control-allow-origin'))
try:
    for m in json.loads(b)['data']: P('md',m['id'],m['attributes']['title'],m['attributes']['links'] and m['attributes']['links'].get('al'))
except Exception as e: P(b[:200])
s,h,b=get('https://kitsu.io/api/edge/manga/38/volumes?page%5Blimit%5D=3',O);P('kitsu',s,h.get('access-control-allow-origin'),b[:500])
