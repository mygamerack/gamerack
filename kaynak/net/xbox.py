# Xbox mağaza numaraları: Xbox'ın arama motorları için yayınladığı site haritasındaki (www.xbox.com/sitemap.xml) ürünleri arşivdeki oyunlarla eşleştirir. Haftada bir çalışır.
# Kullanım: xbox.py <steam.jsonl>. Çıktı: net/xbox.json {oyun kimliği:[ürün numaraları]}. Yalnız ad yetmez: yapımcı ya da yayıncı aynı olmalı; o bilgi yoksa çıkış yılı tutmalı ve arşivde aynı adlı başka oyun olmamalı.
import json,re,sys,os,gzip,urllib.request,datetime,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import uyelik_yaz as u
from concurrent.futures import ThreadPoolExecutor as T
N=os.path.dirname(os.path.abspath(__file__))+'/'
def al(a,n=4):
    for i in range(n):
        try:
            b=urllib.request.urlopen(urllib.request.Request(a,headers={'User-Agent':'game-archive/1.0','Accept-Encoding':'gzip'}),timeout=60).read();return gzip.decompress(b) if b[:2]==b'\x1f\x8b' else b
        except Exception as e:h=e
    raise h
def urunler(ids,pazar,ek=''):return json.loads(al('https://displaycatalog.mp.microsoft.com/v7.0/products?bigIds='+','.join(ids)+f'&market={pazar}&languages=en-us&MS-CV=DGU1mcuYo0WMMp+F.1'+ek))['Products']
BOS={'inc','ltd','llc','co','corp','corporation','gmbh','sa','srl','sro','ab','as','bv','limited','games','game','studio','studios','entertainment','interactive','software','digital','publishing','the','and','of','group','s','a','o','r','l','productions','company','europe','america','japan','kg','oy','pty','sas','spa','sp','z','oo'}
def firma(l):
    R=set()
    for x in l:
        for y in re.split(r'[,/;|]| & ',x or ''):
            k=[w for w in u.yal(y).split()];a=''.join(w for w in k if w not in BOS) or ''.join(k)
            if len(a)>1:R.add(a)
    return R
# Ana oyunun fiyatı sanılmaması gereken sürümler
PAKET=re.compile(r'\b(deluxe|gold|ultimate|complete|anniversary|definitive|launch|legacy|starter|premium|collector\S*|bundle|pack|goty|game of the year|digital edition plus)\b',re.I)
def paket(baslik,ad):return any(w.lower() not in ad.lower() for w in PAKET.findall(baslik))
def tutar(a,b):return any(x==y or min(len(x),len(y))>4 and (x.startswith(y) or y.startswith(x)) for x in a for y in b)
if __name__=='__main__':
    with T(6) as t:
        H=[x for x in re.findall(r'<loc>([^<]+)',al('https://www.xbox.com/sitemap.xml').decode()) if re.search(r'/pdp-(tr-TR|en-US)-sitemap',x)];assert len(H)>4,len(H)
        S={}
        for b in t.map(al,H):
            b=gzip.decompress(b) if b[:2]==b'\x1f\x8b' else b
            for ad,i in re.findall(r'/store/([^/<]+)/([A-Za-z0-9]{12})</loc>',b.decode('utf8','replace')):S[i.upper()]=ad
        assert len(S)>25000,len(S)
        sik=lambda s:re.sub(r'\W|_','',s);AD={sik(a) for a in u.A};C=sorted(i for i,ad in S.items() if any(sik(u.yal(n)) in AD for n in u.adlar(ad.replace('-',' '))))
        P=[p for d in t.map(lambda b:urunler(C[b:b+100],'US'),range(0,len(C),100)) for p in d]
    FR={}
    with open(sys.argv[1]) as f:
        next(f)
        for l in f:x=json.loads(l);FR['e'+str(x['i'])]=firma(x['gl']+x['yy'])
    R={};say=collections.Counter();ret=[]
    for p in P:
        q=p['LocalizedProperties'][0]
        if p.get('ProductType')!='Game':say['oyun değil']+=1;continue
        k={x['PlatformName'] for s in p['DisplaySkuAvailabilities'] for a in s['Availabilities'] for x in a.get('Conditions',{}).get('ClientConditions',{}).get('AllowedPlatforms',[])}
        if 'Windows.Xbox' not in k:say['Xbox konsolunda yok']+=1;continue
        d=(p['MarketProperties'] or[{}])[0].get('OriginalReleaseDate','')[:10];y=int(d[:4]) if d[:4].isdigit() and 2000<int(d[:4])<2040 else 0;f=firma([q.get('DeveloperName'),q.get('PublisherName')]);L=[]
        for duz,n in enumerate(u.adlar(q['ProductTitle'])):
            L=u.A.get(u.yal(n),[])
            if L:break
        if not L:say['adı tutmadı']+=1;continue
        say['ad']+=1;iyi=[a for a in L if tutar(f,FR.get(a[0],()))]
        if not iyi:
            z=[a for a in L if not FR.get(a[0])] # yapımcısı bilinmeyen kayıt: yıl birebir yakın ve ad tek olmalı
            iyi=[a for a in z if len(L)==1 and y and a[2].isdigit() and abs(int(a[2])-y)<2]
            if not iyi:ret.append((q['ProductTitle'],d[:4],q.get('DeveloperName'),q.get('PublisherName'),[(a[0],a[2],sorted(FR.get(a[0],()))) for a in L[:3]]));continue
        for a in iyi:
            if paket(q['ProductTitle'],a[1]):say['paket sürüm']+=1
            else:R.setdefault(a[0],[]).append((duz,p['ProductId']))
    R={g:sorted({i for z,i in l if z==min(l)[0]}) for g,l in R.items()};BAS={p['ProductId']:p['LocalizedProperties'][0]['ProductTitle'] for p in P}
    for i,o in json.load(open(u.O+'uyelik.json'))['o'].items():
        if i not in R and not PAKET.search(BAS.get(o[0],'')):R[i]=[o[0]]
    for a,b in json.load(open(u.O+'hepsi/ozet.json'))['es'].items(): # aynı oyunun iki kaydı
        if a in R or b in R:R.setdefault(a,R.get(b));R.setdefault(b,R[a])
    try:eski=json.load(open(N+'xbox.json'))
    except FileNotFoundError:eski={}
    assert len(R)>len(eski)*.7,('eşleşme beklenmedik biçimde azaldı',len(eski),len(R))
    for i,l in eski.items():R.setdefault(i,l) # mağazadan kalkanın geçmişi kalır
    open(N+'xbox.json','w').write('{\n'+',\n'.join(f'{json.dumps(i)}:{json.dumps(R[i])}' for i in sorted(R))+'\n}\n');print('Xbox',len(S),'sayfa',len(C),'aday',dict(say),'eşleşen oyun',len(R),'reddedilen',len(ret))
    if len(sys.argv)>2:
        json.dump({g:[BAS.get(i,i) for i in l] for g,l in R.items()},open(sys.argv[2],'w'),ensure_ascii=False)
        for x in ret:print(*x,sep=' | ')
