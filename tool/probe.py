import json,re,time,urllib.request,urllib.parse,urllib.error
O={'User-Agent':'tlio-check/1.0 (github.com/Mehdi-F/tlio)','Origin':'https://mehdi-f.github.io','Content-Type':'application/json','Accept':'application/json'}
def req(u,d=None,h={}):
    try:
        r=urllib.request.urlopen(urllib.request.Request(u,data=json.dumps(d).encode() if d is not None else None,headers={**O,**h}),timeout=25); return r.status,r.headers.get('access-control-allow-origin'),json.loads(r.read())
    except urllib.error.HTTPError as e: return e.code,e.headers.get('access-control-allow-origin'),e.read()[:200]
    except Exception as e: return 0,None,str(e)[:200]
Q='query($s:String){Page(page:1,perPage:4){media(search:$s,type:MANGA){id idMal title{romaji english native} status volumes chapters startDate{year} endDate{year} staff(perPage:2){nodes{name{full}}}}}}'
S=['Pokémon Adventures: Red, Green & Blue','Pokémon Adventures: Yellow','Pokémon Adventures: Gold, Silver & Crystal','One Piece','Jujutsu Kaisen','Vinland Saga','Dandadan','Death Note']
for s in S:
    c,cors,j=req('https://graphql.anilist.co',{'query':Q,'variables':{'s':s}})
    if c!=200: print('PROBE anilist',s,c,j); continue
    for k,m in enumerate(j['data']['Page']['media'][:1]):
        t=m['title']['english'] or m['title']['romaji']; print('PROBE ==',s,'->',m['id'],m['idMal'],m['title']['romaji'],'|',m['title']['english'],'|',m['status'],'vol',m['volumes'],'ch',m['chapters'],m['startDate']['year'],m['endDate']['year'])
        # Kitsu
        if m['idMal']:
            c,cors,k1=req(f"https://kitsu.io/api/edge/mappings?filter[externalSite]=myanimelist/manga&filter[externalId]={m['idMal']}&include=item",None,{'Accept':'application/vnd.api+json','Content-Type':'application/vnd.api+json'})
            a=[x['attributes'] for x in (k1.get('included') or [])] if isinstance(k1,dict) else k1
            print('PROBE   kitsu',c,cors,[(x['canonicalTitle'],x.get('volumeCount'),x['status']) for x in a] if isinstance(a,list) else a)
        # MangaUpdates
        for name in dict.fromkeys([t,m['title']['romaji']]):
            c,cors,u=req('https://api.mangaupdates.com/v1/series/search',{'search':name,'perpage':4})
            if c==200:
                for r in u['results'][:3]:
                    i=r['record']['series_id']; c2,co2,d=req(f'https://api.mangaupdates.com/v1/series/{i}')
                    if c2==200: print('PROBE   mu',co2,i,r['hit_title'],'|',d['title'],'|',d['type'],d['year'],'|',repr(d.get('status'))[:150],'completed',d.get('completed'))
                    time.sleep(.4)
            else: print('PROBE   mu',c,cors,u)
        # MangaDex
        c,cors,x=req('https://api.mangadex.org/manga?limit=8&title='+urllib.parse.quote(m['title']['romaji']))
        if c==200:
            for r in x['data']:
                at=r['attributes']
                if (at.get('links') or {}).get('al')==str(m['id']):
                    c3,co3,g=req(f"https://api.mangadex.org/manga/{r['id']}/aggregate"); v=g.get('volumes') if isinstance(g,dict) else None
                    print('PROBE   mdex',cors,at['status'],'lastVolume',at.get('lastVolume'),'agg',len(v) if v else v)
        else: print('PROBE   mdex',c,cors,x)
        # Wikidata
        q='SELECT ?i ?n ?l WHERE{?i wdt:P8731 "%s". OPTIONAL{?i wdt:P2635 ?n} OPTIONAL{?i wdt:P1476 ?l}} LIMIT 3'%m['id']
        c,cors,w=req('https://query.wikidata.org/sparql?format=json&query='+urllib.parse.quote(q)); print('PROBE   wikidata',c,cors,[(b['i']['value'].split('/')[-1],b.get('n',{}).get('value')) for b in w['results']['bindings']] if c==200 else w)
    time.sleep(1)
