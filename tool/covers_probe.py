import json,re,struct,subprocess,sys,urllib.request,urllib.parse,time,hashlib
key=re.search(r'AIza[\w-]+',open('android/app/google-services.json').read()).group(0)
def get(u,head=False):
    try:
        r=urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'Mozilla/5.0'}),timeout=20); return r.read()
    except Exception as e: return str(e)[:40]
def dims(b):
    if isinstance(b,str): return b
    open('/tmp/i','wb').write(b); o=subprocess.run(['file','/tmp/i'],capture_output=True,text=True).stdout; m=re.findall(r'(\d{2,5}) ?x ?(\d{2,5})',o); return (m[-1][0]+'x'+m[-1][1] if m else '?')+' '+hashlib.md5(b).hexdigest()[:5]
T=['Harry Potter and the Order of the Phoenix Rowling','More Tales of the City Maupin','Tales of the City Maupin','Animal Farm Orwell','Germinal Zola','Dr. Jekyll and Mr. Hyde','Pokémon Adventures Yellow','Le Petit Prince','Astérix Le Papyrus de César','Vernon Subutex Despentes','La Horde du Contrevent','Persepolis Satrapi']
for t in T:
    j=json.loads(get('https://www.googleapis.com/books/v1/volumes?maxResults=2&key='+key+'&q='+urllib.parse.quote(t)))
    for v in j.get('items',[])[:2]:
        i=v['id']; d=json.loads(get(f'https://www.googleapis.com/books/v1/volumes/{i}?key={key}')); L=d['volumeInfo'].get('imageLinks',{})
        isbn=next((x['identifier'] for x in d['volumeInfo'].get('industryIdentifiers',[]) if x['type']=='ISBN_13'),None)
        th=L.get('thumbnail','').replace('http:','https:')
        o=[f"thumb {dims(get(th)) if th else '-'}"]
        for k in ('small','medium','large','extraLarge'):
            if k in L: o.append(f"{k} {dims(get(L[k].replace('http:','https:')))}{' tok' if 'imgtk' in L[k] else ''}")
        for n,u in (('fife',f'https://books.google.com/books/publisher/content/images/frontcover/{i}?fife=w600-h900&source=gbs_api'),('z0',f'https://books.google.com/books/content?id={i}&printsec=frontcover&img=1&zoom=0&source=gbs_api'),('z2',f'https://books.google.com/books/content?id={i}&printsec=frontcover&img=1&zoom=2&source=gbs_api'),('z3',f'https://books.google.com/books/content?id={i}&printsec=frontcover&img=1&zoom=3&source=gbs_api')): o.append(f'{n} {dims(get(u))}')
        if isbn: o.append('ol '+dims(get(f'https://covers.openlibrary.org/b/isbn/{isbn}-L.jpg?default=false')))
        print('PROBE',d['volumeInfo']['title'][:28],'|',' | '.join(o),flush=True)
