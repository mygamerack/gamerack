# Steam fiyat geçmişi: Steam'in kendi fiyat bilgisinden (anahtar istemez) Türkiye ve ABD fiyatlarını alır, yalnız değişenleri fiyat/ klasörüne ekler.
# fiyat/<oyun numarası % 256>.json: {"620":"0,143/719,199/999;12,719,999|16"}: gün (1 Ocak 2027'den beri), Türkiye, ABD; indirimliyse "fiyat/asıl", satışta değilse "-"; | sonrası süren indirimin bittiği gün. Fiyatlar sent.
# SteamDB'den veri alınmaz (sitesi yasaklıyor); sayfada yalnız bağlantısı vardır.
import json,sys,os,time,datetime,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import steam_al as s
from concurrent.futures import ThreadPoolExecutor as T
K=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/';F=(K+('../' if os.path.exists(K+'../hepsi') else '../oyun-sitesi/'))+'fiyat/'
TR=datetime.timezone(datetime.timedelta(hours=3));ILK=datetime.date(2027,1,1);gunu=lambda t:(datetime.datetime.fromtimestamp(t,TR).date()-ILK).days
def fiyat(o):
    p=o.get('final_price_in_cents')
    if p is None:return None
    if '$' not in o.get('formatted_final_price','$'):raise SystemExit('Steam para birimi değişmiş: '+o['formatted_final_price'])
    a=int(o.get('original_price_in_cents') or p);p=int(p);b=max([d.get('discount_end_date') or 0 for d in o.get('active_discounts')or[]],default=0)
    return (f'{p}/{a}' if a>p else str(p)),(gunu(b) if b and a>p else None)
def al(cc,eski):
    c={"language":"english","country_code":cc};bilgi={}
    def sorgu(b):return s.sor('IStoreQueryService/Query',{"query":{"start":b,"count":1000 if b>=0 else 1,"sort":2,"filters":{"type_filters":{"include_games":True}}},"context":c,"data_request":{}})
    n=sorgu(0)['metadata']['total_matching_records'];paket=[]
    def oku(l):
        for x in l:
            if x.get('success')!=1 or 'appid' not in x:continue
            o=x.get('best_purchase_option');i=x['appid'];bilgi[i]=('0',None) if x.get('is_free') else fiyat(o) if o else None
            if o and o.get('bundleid') and not x.get('is_free'):paket.append(i) # en iyi seçenek bir paketse oyunun kendi fiyatı ayrıca sorulur
    oge=lambda l,**v:s.sor('IStoreBrowseService/GetItems',{"ids":[{"appid":i} for i in l],"context":c,"data_request":v}).get('store_items')or[]
    with T(4) as t:
        for d in t.map(sorgu,range(0,n,1000)):oku(d.get('store_items')or[])
        assert len(bilgi)>n*.95,(len(bilgi),n)
        yok=sorted(eski-bilgi.keys()) # listede görünmeyen oyun satıştan kalkmış mı, tek tek sorulur
        for d in t.map(lambda b:oge(yok[b:b+200]),range(0,len(yok),200)):oku(d)
        for d in t.map(lambda b:oge(paket[b:b+100],include_all_purchase_options=True),range(0,len(paket),100)):
            for x in d:
                tek=[o for o in x.get('purchase_options')or[] if o.get('packageid') and not o.get('recurrence_info') and o.get('final_price_in_cents')]
                ayni=[o for o in tek if o.get('purchase_option_name','').strip().lower()==x.get('name','').strip().lower()]
                if tek:bilgi[x['appid']]=fiyat((ayni or tek)[0])
        return bilgi
if __name__=='__main__':
    t0=time.time();bugun=gunu(time.time());os.makedirs(F,exist_ok=True);D=[{} for _ in range(256)]
    for z in range(256):
        if os.path.exists(f'{F}{z}.json'):D[z]=json.load(open(f'{F}{z}.json'))
    eski={int(i) for d in D for i in d};B={}
    for cc in('TR','US'):B[cc]=al(cc,eski)
    say=collections.Counter();deg=set()
    for i in B['TR'].keys()|B['US'].keys()|eski:
        d=D[i%256];k=str(i);a,u=B['TR'].get(i),B['US'].get(i);var=k in d
        if not var and not any(x and x[0]!='0' for x in(a,u)):continue # hep ücretsiz olan ya da fiyatı açıklanmayan oyun tutulmaz
        x,y=(a or'-')[0],(u or'-')[0];bit=max([q[1] for q in(a,u) if q and q[1] is not None],default=None)
        L=[e.split(',') for e in d[k].split('|')[0].split(';')] if var else []
        if not L or L[-1][1:]!=[x,y]:
            if L and int(L[-1][0])==bugun:L.pop() # aynı gün ikinci değişiklik: son hâli kalır
            if not L or L[-1][1:]!=[x,y]:L.append([str(bugun),x,y])
            say['değişen' if var else 'yeni']+=1
        v=';'.join(map(','.join,L))+(f'|{bit}' if bit is not None else '')
        if d.get(k)!=v:d[k]=v;deg.add(i%256)
    if eski and say['değişen']>len(eski)*.6:raise SystemExit(f'Fiyatların çoğu birden değişti, yazılmadı: {say}')
    for z in deg:open(f'{F}{z}.json','w').write('{\n'+',\n'.join(f'"{k}":"{D[z][k]}"' for k in sorted(D[z],key=int))+'\n}\n')
    json.dump({'t':int(time.time())},open(F+'t.json','w'));print('Fiyat',sum(map(len,D)),'oyun',dict(say),len(deg),'dosya',round(time.time()-t0),'sn')
