# Xbox fiyat geçmişi: Microsoft'un herkese açık mağaza kataloğundan Türkiye (TL) ve ABD (dolar) fiyatları. Ürün numaraları net/xbox.json'dan (net/xbox.py) gelir.
# Çıktı fiyat/x<kimliğin harf kodları toplamı % 16>.json, satır biçimi net/fiyat.py ile aynı: {"e620":"0,104950/209900,2499/4999|6"}; fiyatlar kuruş ve sent. Başında ürün numarası durur: "9N...:0,..."
import json,sys,os,time,datetime,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from fiyat import gunu,F
from xbox import urunler
from concurrent.futures import ThreadPoolExecutor as T
N=os.path.dirname(os.path.abspath(__file__))+'/';PB={'TR':'TRY','US':'USD'}
def sec(p,m,simdi):
    # Herkesin ödediği fiyat: tam sürüm, satın alınabilir, üyelik şartı (Remediations) yok, Xbox konsolunda geçerli, süresi içinde
    L=[]
    for s in p.get('DisplaySkuAvailabilities',[]):
        for a in s['Availabilities']:
            c=a.get('Conditions',{});q=a.get('OrderManagementData',{}).get('Price',{});bas,son=c.get('StartDate','')[:19],c.get('EndDate','')[:19]
            if s['Sku'].get('SkuType')!='full' or 'Purchase' not in a.get('Actions',[]) or a.get('Remediations') or q.get('CurrencyCode')!=PB[m] or not bas<=simdi<=son:continue
            if 'Windows.Xbox' not in [x['PlatformName'] for x in c.get('ClientConditions',{}).get('AllowedPlatforms',[])]:continue
            x,y=round(q['ListPrice']*100),round(max(q['MSRP'],q['ListPrice'])*100);L.append((x,y,son))
    if not L:return None
    x,y,son=min(L);b=None
    if y>x and son<'2100':b=gunu(datetime.datetime.fromisoformat(son+'+00:00').timestamp()-60)
    return f'{x}/{y}' if y>x else str(x),b
if __name__=='__main__':
    t0=time.time();E=json.load(open(N+'xbox.json'));ids=sorted({i for l in E.values() for i in l});simdi=datetime.datetime.now(datetime.timezone.utc).isoformat()[:19];bugun=gunu(time.time());B={m:{} for m in PB};gor={m:set() for m in PB}
    with T(6) as t:
        for m,P in t.map(lambda a:(a[0],urunler(a[1],a[0],'&actionFilter=Purchase')),[(m,ids[b:b+100]) for m in PB for b in range(0,len(ids),100)]):
            for p in P:
                gor[m].add(p['ProductId']);f=sec(p,m,simdi)
                if f:B[m][p['ProductId']]=f
    for m in PB:assert len(gor[m])>len(ids)*.9,(m,len(gor[m]),len(ids))
    D=[{} for _ in range(16)]
    for z in range(16):
        if os.path.exists(f'{F}x{z}.json'):D[z]=json.load(open(f'{F}x{z}.json'))
    onceki=sum(map(len,D));say=collections.Counter();deg=set()
    for g,l in E.items():
        z=sum(map(ord,g))%16;d=D[z];var=d.get(g);eid=var.split(':')[0] if var else None
        # Birden çok sürüm varsa izlenen sürüm değişmez; ilk seferde ya da satıştan kalkınca fiyatı olan en ucuz ücretli sürüm seçilir
        fy=lambda i:[B[m].get(i) for m in PB]
        if eid in l and any(fy(eid)):i=eid
        else:
            k=[i for i in l if any(x and x[0]!='0' for x in fy(i))]
            asil=lambda i:int((B['US'].get(i) or B['TR'][i])[0].split('/')[-1]) # indirimsiz fiyat
            i=min(k,key=lambda i:(sum(x is None for x in fy(i)),asil(i),i)) if k else eid
        if not i:continue
        a,b=fy(i);x,y=(a or'-')[0],(b or'-')[0];bit=max([q[1] for q in(a,b) if q and q[1] is not None],default=None)
        L=[e.split(',') for e in var.split(':')[1].split('|')[0].split(';')] if var else []
        if not L or L[-1][1:]!=[x,y]:
            if L and int(L[-1][0])==bugun:L.pop()
            if not L or L[-1][1:]!=[x,y]:L.append([str(bugun),x,y])
            say['değişen' if var else 'yeni']+=1
        v=i+':'+';'.join(map(','.join,L))+(f'|{bit}' if bit is not None else '')
        if var!=v:d[g]=v;deg.add(z)
    if onceki and say['değişen']>onceki*.6:raise SystemExit(f'Fiyatların çoğu birden değişti, yazılmadı: {say}')
    for z in deg:open(f'{F}x{z}.json','w').write('{\n'+',\n'.join(f'{json.dumps(k)}:{json.dumps(D[z][k])}' for k in sorted(D[z]))+'\n}\n')
    print('Xbox fiyatı',sum(map(len,D)),'oyun',dict(say),round(time.time()-t0),'sn')
