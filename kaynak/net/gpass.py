# Game Pass hareketleri: Microsoft'un "yeni eklenen", "yakında gelecek" ve "yakında ayrılacak" listeleri + her gün kendi kaydımızla farkı. uyelik_yaz.py'den sonra çalışır.
# gp.json: {"t":gün,"y":yeni,"g":gelecek,"a":ayrılacak,"c":çıkan}; satır "oyun|ürün|işaretler (k konsol, p PC)|gün ya da boş|ad". net/gp-gecmis.json: {"oyun":ilk görüldüğü gün}
import json,os,sys,datetime
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import uyelik_yaz as U
from urllib.request import urlopen,Request
K,O=U.K,U.O;G=lambda u:json.load(urlopen(Request(u,headers={'User-Agent':'game-archive/1.0'}),timeout=25));bu=datetime.date.today().isoformat()
S={'y':{'k':'f13cf6b4-57e6-4459-89df-6aec18cf0538','p':'163cdff5-442e-4957-97f5-1050a3546511'},'g':{'k':'4165f752-d702-49c8-886b-fb57936f6bae','p':'095bda36-f5cd-43f2-9ee1-0a72f371fb96'},'a':{'k':'393f05bf-e596-4ef6-9487-6d4fa0eab987','p':'cc7fc951-d00f-410e-9e02-5e4628e04163'}}
L={}
for b,d in S.items():
    L[b]={}
    for k,i in d.items():
        j=G(f'https://catalog.gamepass.com/sigls/v2?id={i}&language=en-us&market=TR');ad={'y':'added','g':'coming','a':'leaving'}[b]
        assert ad in j[0].get('title','').lower(),(b,k,j[0].get('title')) # liste başka bir şeye dönüştüyse yazılmaz
        for x in j[1:]:L[b][x['id']]=L[b].get(x['id'],'')+k
P=U.P;yok=[i for d in L.values() for i in d if i not in P]
for n in range(0,len(yok),20):
    for p in G('https://displaycatalog.mp.microsoft.com/v7.0/products?bigIds='+','.join(yok[n:n+20])+'&market=US&languages=en-us&MS-CV=DGU1mcuYo0WMMp+F.1')['Products']:
        P[p['ProductId']]={'n':p['LocalizedProperties'][0]['ProductTitle'],'d':(p['MarketProperties']or[{}])[0].get('OriginalReleaseDate','')[:10]}
V=json.load(open(O+'uyelik.json'))['o'];var={g for g,x in V.items() if set('kp')&set(x[1])};urun={x[0]:g for g,x in reversed(V.items())}
def oyun(i):
    if i in U.EL:return(U.EL[i]or[''])[0]
    if i in urun:return urun[i]
    c,u=U.esle(P[i]) if i in P else(None,0);return c[0][0] if c and u<2 else''
Y=K+'net/gp-gecmis.json';H=json.load(open(Y)) if os.path.exists(Y) else {g:'' for g in var};e=json.load(open(O+'gp.json')) if os.path.exists(O+'gp.json') else {'c':[]}
git=[g for g in H if g not in var];yeni=[g for g in var if g not in H]
assert len(git)<max(60,len(H)*.15),('çok oyun birden çıktı',len(git))
AD={a[0]:a[1] for l in U.A.values() for a in l};sinir=(datetime.date.today()-datetime.timedelta(60)).isoformat()
c=[x for x in e['c'] if x.split('|')[3]>=sinir and x.split('|')[0] not in var]+['|'.join([g,'','',bu,AD.get(g,'')]) for g in git if g in AD]
for g in git:del H[g]
for g in yeni:H[g]=bu
sat=lambda b:['|'.join([g:=oyun(i),i,k,H.get(g,'') if b=='y' else '',U.re.sub('[™®©|]','',P[i]['n']).strip()]) for i,k in L[b].items() if i in P and (oyun(i) or not U.re.search(r'season pass|expansion|add-?on|\bdlc\b|\bpack\b|upgrade|bundle',P[i]['n'],U.re.I))]
def tek(l): # aynı oyunun PC ve konsol ürünü bir satır olur
    r={}
    for x in l:
        q=x.split('|');a=q[0] or q[4]
        if a in r:r[a][2]=''.join(sorted(set(r[a][2]+q[2])))
        else:r[a]=q
    return['|'.join(q) for q in r.values()]
j={'t':bu,**{b:tek(sat(b)) for b in'yga'},'c':c};json.dump(j,open(O+'gp.json','w'),ensure_ascii=False,separators=(',',':'));json.dump(H,open(Y,'w'),separators=(',',':'),sort_keys=True,indent=0)
print('Game Pass',{k:len(v) for k,v in j.items() if k!='t'},'arşivde yok:',[x for b in'yga' for x in j[b] if x[0]=='|'])
