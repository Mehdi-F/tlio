import json,urllib.request,urllib.error,time,collections
O={'Origin':'https://mehdi-f.github.io','Referer':'https://mehdi-f.github.io/','User-Agent':'Mozilla/5.0'}
def get(u):
    try:
        x=urllib.request.urlopen(urllib.request.Request(u,headers=O),timeout=30);return x.status,x.headers,x.read()
    except urllib.error.HTTPError as e: return e.code,e.headers,e.read()
    except Exception as e: return 0,{},str(e).encode()
P=lambda *a:print('PROBE',*a)
s,h,b=get('https://api.mangabaka.org/v1/series/377/images?limit=50');d=json.loads(b);x=[q for q in d['data'] if q['type']=='volume'][0]
P('structure',json.dumps({k:v for k,v in x.items() if k!='hashes'})[:1500]);P('pagination',d.get('pagination'),dict((k,v) for k,v in h.items() if 'rate' in k.lower() or 'cache' in k.lower()))
for q in ('type=volume&limit=50','type=volume&language=ja&limit=50','type=volume&language=en&limit=100','type[]=volume&limit=50','limit=100','limit=200&type=volume'):
    s,h,b=get('https://api.mangabaka.org/v1/series/377/images?'+q)
    try: d=json.loads(b);P(q,s,len(d['data']),d.get('pagination',{}).get('count'),collections.Counter((z['type'],z['language']) for z in d['data']).most_common(4))
    except Exception as e:P(q,s,b[:200])
def urls(o,p=''):
    if isinstance(o,dict):
        for k,v in o.items(): yield from urls(v,p+'.'+k)
    elif isinstance(o,str) and o.startswith('http'): yield p,o
for p,u in urls(x):
    s,h,b=get(u);P('image',p,u[:110],s,h.get('access-control-allow-origin'),h.get('content-type'),len(b))
ids=dict(OnePiece=30013,GoldSilver=121054,Frieren=118586,Berserk=30002,Red=121017,Yellow=121023,Dandadan=132029,OnePunch=74347,Uzumaki=30436,SilentVoice=78621,Solanin=33731,Naruto=30011,Chainsaw=105778,Ruby=121055)
for n,i in ids.items():
    s,h,b=get(f'https://api.mangabaka.org/v1/source/anilist/{i}')
    try:x=json.loads(b)['data']['series'][0]
    except Exception:P(n,'absent',s);continue
    got=collections.defaultdict(set);page=1;tot=0
    while page<12:
        s,h,b=get(f"https://api.mangabaka.org/v1/series/{x['id']}/images?limit=100&page={page}");d=json.loads(b)
        if 'data' not in d:P(n,s,b[:150]);break
        for z in d['data']:
            if z['type']=='volume': got[z['language']].add(z['index'])
        tot+=len(d['data']);page+=1
        if not d.get('pagination',{}).get('next'):break
        time.sleep(.4)
    P(n,'serie',x['id'],'final',x.get('final_volume'),'images',tot,'pages',page-1,{k:(len(v),sorted(v,key=lambda q:float(q) if q and q.replace('.','').isdigit() else 9999)[:3]) for k,v in sorted(got.items(),key=lambda q:-len(q[1]))[:5]})
