import json,re,time,urllib.request,urllib.parse,urllib.error
O={'User-Agent':'tlio-check/1.0 (github.com/Mehdi-F/tlio)','Origin':'https://mehdi-f.github.io','Content-Type':'application/json','Accept':'application/json'}
def req(u,d=None,h={}):
    try:
        r=urllib.request.urlopen(urllib.request.Request(u,data=json.dumps(d).encode() if d is not None else None,headers={**O,**h}),timeout=25); return r.status,r.headers.get('access-control-allow-origin'),json.loads(r.read())
    except urllib.error.HTTPError as e: return e.code,e.headers.get('access-control-allow-origin'),e.read()[:200]
    except Exception as e: return 0,None,str(e)[:200]
Q='query($s:String){Page(page:1,perPage:4){media(search:$s,type:MANGA){id idMal title{romaji english native} status volumes chapters startDate{year} endDate{year} staff(perPage:2){nodes{name{full}}}}}}'

Q=Q.replace('perPage:4','perPage:25').replace('volumes chapters','volumes chapters format')
seen={}
for s in ['Pocket Monsters SPECIAL','Pokemon Adventures','Pokémon SPECIAL','Pokemon Yellow','Pokemon Red']:
    c,cors,j=req('https://graphql.anilist.co',{'query':Q,'variables':{'s':s}})
    for m in (j['data']['Page']['media'] if c==200 else []):
        if m['id'] in seen: continue
        seen[m['id']]=m; print('PROBE ==',m['id'],m['idMal'],m['title']['romaji'],'|',m['title']['english'],'|',m['status'],m['format'],'vol',m['volumes'],'ch',m['chapters'],m['startDate']['year'],m['endDate']['year'])
    time.sleep(1)
P=[m for m in seen.values() if re.search('dventures|SPECIAL|Special',str(m['title']))]
for m in P[:14]:
    c,cors,k1=req(f"https://kitsu.io/api/edge/mappings?filter[externalSite]=myanimelist/manga&filter[externalId]={m['idMal']}&include=item",None,{'Accept':'application/vnd.api+json','Content-Type':'application/vnd.api+json'})
    a=[(x['attributes']['canonicalTitle'],x['attributes'].get('volumeCount'),x['attributes']['status']) for x in (k1.get('included') or [])] if isinstance(k1,dict) else k1
    q='SELECT ?i ?iLabel ?n ?u WHERE{?i wdt:P8731 "%s". OPTIONAL{?i p:P2635/psv:P2635 ?v. ?v wikibase:quantityAmount ?n; wikibase:quantityUnit ?u} SERVICE wikibase:label{bd:serviceParam wikibase:language "en"}} LIMIT 5'%m['id']
    c,cors,w=req('https://query.wikidata.org/sparql?format=json&query='+urllib.parse.quote(q)); print('PROBE  ',m['id'],m['title']['english'] or m['title']['romaji'],'kitsu',a,'wd',[(b['iLabel']['value'],b.get('n',{}).get('value'),b.get('u',{}).get('value','').split('/')[-1]) for b in w['results']['bindings']] if c==200 else (c,w))
    c,cors,x=req('https://api.jikan.moe/v4/manga/%s'%m['idMal']); print('PROBE     mal',x['data']['title'],x['data']['volumes'],x['data']['status'],x['data']['published']['string'] if c==200 else x) if c==200 else print('PROBE     mal',c)
    time.sleep(1.2)
# unités et précisions Wikidata
for al in ['30013','30642','132029','101517','30002','105398','85486','74347','31706','53390']:
    q='SELECT ?iLabel ?n ?u ?uLabel ?t ?p WHERE{?i wdt:P8731 "%s"; p:P2635 ?s. ?s psv:P2635 ?v. ?v wikibase:quantityAmount ?n; wikibase:quantityUnit ?u. OPTIONAL{?s pq:P585 ?t} OPTIONAL{?s pq:P518 ?p} SERVICE wikibase:label{bd:serviceParam wikibase:language "en"}}'%al
    c,cors,w=req('https://query.wikidata.org/sparql?format=json&query='+urllib.parse.quote(q)); print('PROBE wd',al,[(b['iLabel']['value'],b['n']['value'],b['uLabel']['value'],b.get('t',{}).get('value','')[:10],b.get('p',{}).get('value','').split('/')[-1]) for b in w['results']['bindings']] if c==200 else (c,w)); time.sleep(.6)
O.pop('Origin')
for t in ['One Piece','Pokemon Adventures']:
    c,cors,u=req('https://api.mangaupdates.com/v1/series/search',{'search':t,'perpage':3}); print('PROBE mu sans origine',c,(u['results'][0]['record']['title'] if c==200 else u))
    if c==200:
        for r in u['results'][:3]:
            c2,co2,d=req(f"https://api.mangaupdates.com/v1/series/{r['record']['series_id']}"); print('PROBE   ',d['title'],repr(d.get('status'))[:260]) if c2==200 else None
