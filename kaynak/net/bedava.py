# Şu an bedava dağıtılan oyunlar. Steam ve Xbox: fiyat/ kayıtlarında fiyatı 0'a inmiş ücretli oyunlar (fiyat.py ve xfiyat.py'den sonra çalışır). Epic: mağazanın kendi haftalık listesi.
# fiyat/bedava.json: {"t":zaman,"l":["e123|e|1799337600|payday-3|PAYDAY 3|"]}: arşivdeki oyun (yoksa boş), e Epic / s Steam / x Xbox, bitiş anı ya da boş, mağaza adresi, ad, başlayacağı an (yalnız yakında başlayacaklarda)
import json,os,sys,time,datetime,urllib.request
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from fiyat import F,ILK,TR;import uyelik_yaz as U
Y=F+'bedava.json';simdi=int(time.time());R=[]
an=lambda s:int(datetime.datetime.fromisoformat(s.replace('Z','+00:00')).timestamp())
gunsonu=lambda g:int(datetime.datetime.combine(ILK+datetime.timedelta(g),datetime.time(20,0),TR).timestamp())
def epic():
    u='https://store-site-backend-static.ak.epicgames.com/freeGamesPromotions?locale=en-US&country=TR&allowCountries=TR,US';r=[]
    for e in json.load(urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'game-archive/1.0'}),timeout=25))['data']['Catalog']['searchStore']['elements']:
        p=e.get('promotions') or {};ad=e['title'].strip()
        if 'mystery' in ad.lower():continue
        yer=next((m['pageSlug'] for m in((e.get('catalogNs')or{}).get('mappings')or[])+(e.get('offerMappings')or[]) if m.get('pageSlug')),None) or (e.get('productSlug')or'').replace('/home','')
        for ne in('promotionalOffers','upcomingPromotionalOffers'):
            for o in[o for g in p.get(ne)or[] for o in g['promotionalOffers']]:
                if (o.get('discountSetting')or{}).get('discountPercentage')!=0 or an(o['endDate'])<simdi:continue
                b=an(o['startDate']);c,_=U.esle({'n':ad,'d':''});r.append([c[0][0] if c else '','e',an(o['endDate']),yer,ad,b if b>simdi else ''])
    return r
try:R+=epic()
except Exception as h:
    print('Epic alınamadı, eski liste kalır:',h)
    if os.path.exists(Y):R+=[q for q in(x.split('|') for x in json.load(open(Y))['l']) if q[1]=='e' and int(q[2])>simdi]
AD={i:L0[1] for L in U.A.values() for L0 in L for i in[L0[0]]}
for f in os.listdir(F):
    k=f[:-5].lstrip('x')
    if not k.isdigit():continue
    for i,v in json.load(open(F+f)).items():
        x=f[0]=='x';v=v.split(':',1)[1] if x else v;a,_,b=v.partition('|');son=a.split(';')[-1].split(',')[1:]
        if not any(q.startswith('0/') for q in son) or b and gunsonu(int(b))<simdi:continue
        g=i if x else 'e'+i if 'e'+i in AD else 's'+i if 's'+i in AD else ''
        if g:R.append([g,'x' if x else 's',gunsonu(int(b)) if b else '',i if not x else '',AD.get(g,''),''])
R=sorted({(q[1],q[3] or q[0]):q for q in R}.values(),key=lambda q:(bool(q[5]),'esx'.index(q[1]),q[4]))
json.dump({'t':simdi,'l':['|'.join(str(z).replace('|',' ') for z in q) for q in R]},open(Y,'w'),separators=(',',':'),ensure_ascii=False);print('Bedava',len(R),R[:6])
