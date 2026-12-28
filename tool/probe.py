import json,re,time,urllib.request,urllib.parse,urllib.error
O={'User-Agent':'tlio-check/1.0 (github.com/Mehdi-F/tlio)','Origin':'https://mehdi-f.github.io','Content-Type':'application/json','Accept':'application/json'}
def req(u,d=None,h={}):
    try:
        r=urllib.request.urlopen(urllib.request.Request(u,data=json.dumps(d).encode() if d is not None else None,headers={**O,**h}),timeout=25); return r.status,r.headers.get('access-control-allow-origin'),json.loads(r.read())
    except urllib.error.HTTPError as e: return e.code,e.headers.get('access-control-allow-origin'),e.read()[:200]
    except Exception as e: return 0,None,str(e)[:200]

for host in ['https://api.mangabaka.org','https://api.mangabaka.dev']:
    c,cors,j=req(host+'/v1/source/anilist/30013'); print('PROBE',host,c,cors,json.dumps(j)[:200] if isinstance(j,(dict,list)) else j)
H='https://api.mangabaka.org'
IDS=[30013,132029,101517,30642,30002,31706,53390,121017,121023,121054,30928,116166,85486,74347,105398,30021,87216,118586]
for al in IDS:
    c,cors,j=req(f'{H}/v1/source/anilist/{al}')
    if c!=200: print('PROBE',al,c,cors,j); time.sleep(.5); continue
    d=j.get('data',j); L=d.get('series',d) if isinstance(d,dict) else d; L=L if isinstance(L,list) else [L]
    for x in L[:2]:
        if al==30013: print('PROBE KEYS',sorted(x)); print('PROBE SRC',json.dumps(x.get('source'))[:900]); print('PROBE VOL',{k:v for k,v in x.items() if re.search('vol|chap|status|state|year|updated|publish',k)})
        print('PROBE',al,cors,x.get('title'),'|',x.get('status'),'final_volume',x.get('final_volume'),'final_chapter',x.get('final_chapter'),'total',x.get('total_volumes'),x.get('total_chapters'))
    time.sleep(.6)
