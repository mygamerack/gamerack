# Xbox Game Pass ve EA Play katalogları (Microsoft): hangi oyun hangi üyelikte. Çıktı net/uyelik.json
import json,urllib.request,sys,os
from concurrent.futures import ThreadPoolExecutor as T
L={'k':'f6f1f99f-9b49-4ccd-b3bf-4d9767a77f5e','p':'fdd9e2a7-0fee-49f6-ad69-4354098401ff','e':'b8900d09-a491-44cc-916e-32b5acae621b','f':'1d33fbb9-b895-4732-a8ca-a55c8b99fa2c'} # konsol, PC, EA konsol, EA PC
def G(u):
    for i in range(3):
        try:return json.load(urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'game-archive/1.0'}),timeout=25))
        except Exception as e:h=e
    raise h
def liste(a):
    m,k=a;return a,[x['id'] for x in G(f'https://catalog.gamepass.com/sigls/v2?id={L[k]}&language=en-us&market={m}') if 'id' in x]
U={}
with T(8) as t:
    for (m,k),ids in t.map(liste,[(m,k) for m in('TR','US') for k in L]):
        assert len(ids)>30,(m,k,len(ids))
        for i in ids:U.setdefault(i,{}).setdefault(m,'');U[i][m]+=k
    ids=sorted(U);P={}
    def urun(a):
        m,b=a;return m,G('https://displaycatalog.mp.microsoft.com/v7.0/products?bigIds='+','.join(b)+f'&market={m}&languages=en-us&MS-CV=DGU1mcuYo0WMMp+F.1')['Products']
    for m,r in t.map(urun,[(m,ids[i:i+20]) for m in('US','TR') for i in range(0,len(ids),20)]):
        for p in r:
            if p['ProductId'] in P:continue
            q=p['LocalizedProperties'][0];d=(p['MarketProperties'] or[{}])[0].get('OriginalReleaseDate','')[:10]
            P[p['ProductId']]={'n':q['ProductTitle'],'y':q.get('DeveloperName',''),'b':q.get('PublisherName',''),'d':d,'t':p.get('ProductType'),'u':U[p['ProductId']]}
assert len(P)>len(U)*.95,(len(U),len(P))
json.dump(P,open(os.path.dirname(os.path.abspath(__file__))+'/uyelik.json','w'),ensure_ascii=False,indent=0);print(len(U),len(P),[i for i in U if i not in P][:9])
