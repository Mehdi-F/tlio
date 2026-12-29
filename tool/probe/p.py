import json,urllib.request,urllib.error,time,collections
O={'Origin':'https://mehdi-f.github.io','Referer':'https://mehdi-f.github.io/','User-Agent':'Mozilla/5.0'}
def get(u):
    try:
        x=urllib.request.urlopen(urllib.request.Request(u,headers=O),timeout=30);return x.status,x.headers,x.read()
    except urllib.error.HTTPError as e: return e.code,e.headers,e.read()
    except Exception as e: return 0,{},str(e).encode()
P=lambda *a:print('PROBE',*a)
ids=dict(OnePiece=30013,GoldSilver=121054,Frieren=118586,Berserk=30002,Red=121017,Yellow=121023,Dandadan=132029,OnePunch=74347,Uzumaki=30436,SilentVoice=78621,Solanin=33731,Naruto=30011,Chainsaw=105778,Ruby=121055,Vagabond=30656,Kaguya=86635,Spy=108556,Monster=30001,Blame=30149,Yotsuba=30104,Vinland=30642,Oshi=117195)

import io,base64
from PIL import Image
for n,i in ids.items():
    s,h,b=get(f'https://api.mangabaka.org/v1/source/anilist/{i}')
    try:x=json.loads(b)['data']['series'][0]
    except Exception:P(n,'absent',s);continue
    out=[]
    for l in ('ja','fr','en'):
        got={};dup=0;notes=collections.Counter();page=1
        while page<6:
            s,h,b=get(f"https://api.mangabaka.org/v1/series/{x['id']}/images?type=volume&language={l}&limit=50&page={page}");d=json.loads(b)
            if 'data' not in d:P(n,s,b[:150]);break
            for z in d['data']:
                q=z['index_numeric'];dup+=q in got;notes[z['note']]+=1
                if q not in got or z['note'] is None: got[q]=z
            page+=1
            if not d.get('pagination',{}).get('next'):break
        w=sorted(q for q in got if q and q==int(q));miss=[v for v in range(1,int(max(w,default=0))+1) if v not in got]
        out.append(f"{l}:{len(w)} max {max(w,default=0)} manque {miss[:6]} doubles {dup} notes {notes.most_common(3)}")
        if l=='ja' and n in('OnePiece','GoldSilver','Frieren','Dandadan','Yellow','Ruby','Red'):
            for v in w[:30:4 if n=='OnePiece' else 1][:9]:
                u=got[v]['image']['x350']['x1'];s,h,b=get(u);im=Image.open(io.BytesIO(b)).convert('RGB')
                if v==1:P('taille',n,im.size,got[v]['image']['raw']['width'],got[v]['image']['raw']['height'],got[v]['content_rating'])
                im.thumbnail((230,340));o=io.BytesIO();im.save(o,'JPEG',quality=70);print('IMG',n,int(v),base64.b64encode(o.getvalue()).decode())
    P(n,'final',x.get('final_volume'),' || '.join(out));time.sleep(.3)
