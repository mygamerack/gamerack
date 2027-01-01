# Haftalık veritabanı güncellemesi: steam_al.py çıktısını sitenin dosyalarına işler. Kullanım: veri_yaz.py steam.jsonl [konsol.json] [--dene klasör] [--takvim: yalnız çıkış tarihleri]
# Kimlikler hiç değişmez: üyelerin kütüphanesi, takibi ve yorumları kimliğe bağlıdır. Eldeki kayıt silinmez.
# Çıkanların tarihi kesinleşir, ertelenenler düzelir, yeni oyunlar bilinirlik sırasındaki yerine eklenir, en çok beklenenler takvime girer.
import json,re,sys,os,unicodedata,datetime,collections,subprocess,statistics,io,colorsys,bisect
from zoneinfo import ZoneInfo
from concurrent.futures import ThreadPoolExecutor as T
N=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,N)
from steam_al import sor
import ulasim_yaz as UL,konsol_yaz as KY
O=os.path.join(N,'../..','') if os.path.exists(N+'/../../hepsi') else '/home/user/oyun-sitesi/'
HF='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKL';PT=ZoneInfo('America/Los_Angeles');BUGUN=datetime.date.today();BG=int(BUGUN.strftime('%Y%m%d'))
ILK=20001 # hepsi/0.json'daki oyun sayısı
KAPAKLI=12000 # bu sıraya kadar olan oyunların kapağı gösterilir
AY='Ocak Şubat Mart Nisan Mayıs Haziran Temmuz Ağustos Eylül Ekim Kasım Aralık'.split()
# --- Etiketlerden türler
TUR=[[19,4106,1646,4158,3955,42804,4231],[21,4106,1698],[122,4231,4434,4474,17305,21725,10695,1754],[4231],[29482],[4434],[1695,1100689],[1774,1663,3814,4637,1023537,5547,353880,1199779,620519,4758,176981],[1667,1721,3978,7432],[1662,3978,1100689],[1716,3959,42804,1091588,454187],[1628],[1625,3798,5379,5395,3877,5537],[9,1741,14139,3813,1676,4364,1670,1645,1723,21725],[599,15564,560542,615955,35079,1100687,16598,1100688],[4328,1643,7332,12472,220585,255534],[87918,22602,4520,10235,9551,889937],[1664,5537,1738,6129],[1742,6426,11014,5900,4486],[3799],[4736,1743,6506],[699,4102],[701,1254546],[1666,32322,791774,1091588,9271],[3843,1685,3859,3841,7368,1775,128,1754],[1754,128],[1687],[1752,1621,1027],[916648]]
TAD='aksiyon|macera|ryo|aksiyon ryo|souls-like|jryo|açık dünya|nişancı|korku|hayatta kalma|roguelike|metroidvania|platform|strateji|simülasyon|şehir kurma|yaşam simülatörü|bulmaca|zengin hikâye|görsel roman|dövüş|yarış|spor|kart oyunu|eşli|devasa çok oyunculu|gizlilik|ritim|yaratık toplama|simülasyon'.split('|')
def turler(x):
    t=[a for a in x['t'] if a not in(492,493,4182,597,113)][:12];o=[]
    for i,k in enumerate(TUR):
        p=[t.index(a) for a in k if a in t]
        if p:o.append((min(p)+(5 if i in(0,1,2,14,24) else 0),i))
    y=[i for _,i in sorted(o)][:6];UL.R[x['i']]=[0,[(a,0) for a in x['t']]]
    return([29]+[i for i in y if i!=14][:3]+[14] if UL.uy(x['i'],x['n']) else y),t[:9]
# --- Ad ve süzgeç (ilk kurulumla aynı kurallar)
def nz(s):
    s=unicodedata.normalize('NFKD',s.lower().replace('™','').replace('®','').replace('&',' and ').replace('×','x'));s=''.join(c for c in s if not unicodedata.combining(c))
    s=re.sub(r'[^\w]+',' ',re.sub(r"['’`.]",'',s))
    for a,b in(('viii','8'),('vii','7'),('vi','6'),('iv','4'),('iii','3'),('ii','2'),('ix','9'),('xiii','13'),('the','')):s=re.sub(rf'\b{a}\b',b,s)
    return s.replace(' ','')
KOTU=re.compile(r'hentai|futanari|\bmilf|porn|\bsex\b|\bsexy\b|nsfw|ecchi|\bboobs|18\+|\bincest|\bnude|bdsm|succubus|erotic|strip ?poker|\blewd|\bnaked|\bnudist|\borgy|fetish|\bslut|\bhorny|\bpussy|harem|\bbrothel|waifu|oppai|cuckold|cuckqueen|\blust\b|massage',re.I)
CP=re.compile(r'\b(demo|playtest|soundtrack|dedicated server|benchmark|artbook|wallpaper|teaser|sdk|dlc|ost|beta test|closed beta|test server|public test)\b',re.I)
def uygun(x):
    n=x['n'];return bool(n) and not(3 in x['ds'] or 4 in x['ds'] or {9130,24904}&set(x['t']) or 12095 in x['t'][:4] or 6650 in x['t'][:3] or KOTU.search(n) or CP.search(n) or n.lower() in('sex','girls'))
ad=lambda s:re.sub(r'\s+',' ',s.replace('|','¦').replace('™','').replace('®','')).strip()
gun=lambda t:int(datetime.datetime.fromtimestamp(t,PT).strftime('%Y%m%d')) if t else 0
tire=lambda d:f'{d//10000}-{d//100%100:02}-{d%100:02}'
def cikis(x): # çıkmış oyunun tarihi
    a,b=gun(x['d']),gun(x['o']);return min(a,b) if a and b and b>19700000 else a or b
def bekleyen(x): # çıkmamış oyunun arşivdeki tarih yazısı
    d,c=gun(x['d']),x['cd'];return(str(d) if c=='date_full' else str(d//100) if c=='date_month' else str(d//10000) if c in('date_quarter','date_year') else '')+'?' if d else '?'
def donem(x): # takvimdeki dönem: (d,w,k)
    d,c=gun(x['d']),x['cd'];y=d//10000;m=d//100%100
    if not d or c not in('date_full','date_month','date_quarter','date_year'):return'','Tarih yok','9998'
    if c=='date_full':return tire(d),'',tire(d)
    return'',f'{AY[m-1]} {y}' if c=='date_month' else f"{y} {['ilk','ikinci','üçüncü','son'][(m-1)//3]} çeyrek" if c=='date_quarter' else str(y),tire(d)
def sahne_no(s):
    h=0
    for c in s:h=(h*31+ord(c))&0xffffffff
    return h%512
def sahne(x):
    a,b,ss=x['g'];y=[];e=''
    if ss:m=re.fullmatch(r'(?:([0-9a-f]{40})/)?ss_([0-9a-f]{40})\.jpg',ss[0]);e='S'+('*'+m[2] if m and m[1]==m[2] else '-'+m[2] if m and not m[1] else ss[0])
    if a and not(x['i']==1328670 and e):y.append('S'+a.replace('library_hero.jpg','~')+(('+' if b==a.replace('.jpg','_2x.jpg') else '|'+b) if b else ''))
    if e:y.append(e)
    return'\n'.join(y)
def istek_listesi():
    def al(s):
        for n in range(5):
            r=subprocess.run(['curl','-s','--compressed','-m','40',f'https://store.steampowered.com/search/results/?query&start={s}&count=100&filter=popularwishlist&category1=998&infinite=1&l=english&cc=us'],capture_output=True).stdout
            try:d=json.loads(r);return d['total_count'],[int(a) for a in re.findall(r'data-ds-appid="(\d+)"',d['results_html'])]
            except Exception:__import__('time').sleep(6*(n+1))
        return 0,[]
    n,L=al(0)
    with T(4) as t:
        for _,l in t.map(al,range(100,min(n,6000),100)):L+=l
    return list(dict.fromkeys(L))
def tanitim(I): # Türkçe kısa tanıtımlar
    R={}
    def al(l):
        d=sor('IStoreBrowseService/GetItems',{"ids":[{"appid":i} for i in l],"context":{"language":"turkish","country_code":"US"},"data_request":{"include_basic_info":True}})
        return{x['appid']:(x.get('basic_info')or{}).get('short_description','') for x in d.get('store_items')or[] if 'appid' in x}
    with T(4) as t:
        for r in t.map(al,[I[i:i+100] for i in range(0,len(I),100)]):R.update(r)
    tr=lambda s:bool(re.search(r'[ğışİŞĞ]|\b(ve|bir|için|ile|bu|oyun\w*)\b',s));tz=lambda s:re.sub(r'\s+',' ',__import__('html').unescape(s)).replace('|','/').strip()
    return{i:tz(s) for i,s in R.items() if tr(s)}
# --- Büyük görselin baskın rengi ve odağı
def gorsel(yol):
    from PIL import Image
    r=subprocess.run(['curl','-sf','-m','40','https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/'+yol.replace('_2x.jpg','.jpg')],capture_output=True)
    try:im=Image.open(io.BytesIO(r.stdout)).convert('RGB')
    except Exception:return None
    if im.width<1500:return None
    b=[[0]*4 for _ in range(12)];k=im.resize((64,21));P=[k.getpixel((x,y)) for y in range(21) for x in range(64)]
    for r_,g,l in P:
        h,s,v=colorsys.rgb_to_hsv(r_/255,g/255,l/255);w=s*s*v
        if v>.18:q=b[int(h*12)%12];q[0]+=w;q[1]+=r_*w;q[2]+=g*w;q[3]+=l*w
    q=max(b,key=lambda x:x[0]);renk='#a9b4bb'
    if q[0]>=26:h,s,v=colorsys.rgb_to_hsv(*[x/q[0]/255 for x in q[1:]]);renk='#'+''.join(f'{round(x*255):02x}' for x in colorsys.hsv_to_rgb(h,min(s,.75),max(v,.82)))
    W,H=96,31;k=im.resize((W,H));p=lambda x,y:k.getpixel((x,y));f=lambda a,b:max(abs(i-j) for i,j in zip(a,b));K=[0]*(W-1);t=0
    for y in range(H-1):
        for x in range(W-1):e=max(0,f(p(x,y),p(x+1,y))+f(p(x,y),p(x,y+1))-14);K[x]+=e;t+=e
    if t/((W-1)*(H-1))<4.5:return None
    en,o=-1,50
    for j in range(W-26):
        s=sum(K[j:j+26]);z=s*(1-.5*abs((j+13)/95-.5))
        if z>en:en=z;o=round(100*sum(K[a]*(a+.5) for a in range(j,j+26))/s/95) if s else 50
    return[renk,o]
def yaz(p,s):
    p=C+p;os.makedirs(os.path.dirname(p),exist_ok=True)
    if os.path.lexists(p):
        if open(p).read()==s:return
        os.remove(p)
    open(p,'w').write(s)
kisa=lambda o:json.dumps(o,ensure_ascii=False,separators=(',',':'))
def ana(dosya,konsol=None,takvim=0):
    say=collections.Counter()
    with open(dosya) as f:P=json.loads(f.readline());S={x['i']:x for x in map(json.loads,f)}
    Z=json.load(open(O+'hepsi/ozet.json'));R=[(x.split('|')+['']*9)[:9] for z in range(Z['k']) for x in json.load(open(f'{O}hepsi/{z}.json'))]
    PF=[json.load(open(f'{O}profil/{k}.json')) for k in range(len(Z['pb']))];L=[x for p in PF for x in p['s']];TT=PF[0]['t'];G=json.load(open(O+'games.json'));AD=json.load(open(O+'img/b/adres.json'))
    n0,g0=len(R),len(G);assert n0==len(L)==Z['n'],(n0,len(L),Z['n']);R=[q+[l] for q,l in zip(R,L)] # q[9]: profil satırı
    sid=lambda i:int(i[1:]) if i[0] in'se' and i[1:].isdigit() else 0
    # 1) Arşivdeki Steam oyunları
    for q in R:
        x=S.get(int(q[0])) if q[0].isdigit() else None
        if not x:continue
        bek=not q[2] or q[2][-1]=='?'
        if x['cs']:
            if bek or q[3]=='a':
                y=bekleyen(x)
                if y!=q[2]:q[2]=y;say['bekleyenin tarihi']+=1
                if q[3]=='a' and ad(x['n']) and ad(x['n'])!=q[1]:q[1]=ad(x['n']);say['ad']+=1
        elif bek and cikis(x):q[2]=str(cikis(x));say['çıktı']+=1
        pc=str(x['pc'] or '') if x['r']>=10 else ''
        if pc and pc!=q[5]:q[5]=pc;say['beğeni']+=1
        if not q[4]:q[4]=''.join(HF[i] for i in turler(x)[0])
    # 2) Bitirme süresi tahmini: aynı türlerdeki oyunların ortancası
    M=collections.defaultdict(list)
    for q in R[:120000]:
        m=re.match(r'~?(\d*\.?\d+)',q[8])
        if m:
            for n in(3,2,1):M[q[4][:n]].append(float(m[1]))
    M={k:statistics.median(v) for k,v in M.items() if len(v)>14}
    def sure(y):
        k=''.join(HF[i] for i in y);h=next((M[k[:n]] for n in(3,2,1) if k[:n] in M),3);return'~'+f'{min([.5,1,1.5,2,3,4,5,6,8,10,12,15,20,25,30,40,50,60,80,100],key=lambda a:abs(a-h)):g}'
    prof=lambda x,t='':'|'.join(['',ad(', '.join(x['gl'])),ad(', '.join(x['yy'])),t]).rstrip('|')
    # 3) Takvim: ertelenen, çıkan, tarihi kesinleşen oyunlar
    ist=[] if takvim else istek_listesi();sira={i:n+1 for n,i in enumerate(ist)};assert takvim or len(ist)>1000,len(ist)
    cn=collections.defaultdict(list)
    for x in S.values():
        if x['cs']:cn[nz(x['n'])].append(x)
    fark=lambda a,b:abs((datetime.date.fromisoformat(a)-datetime.date.fromisoformat(b)).days) if a and b else 999
    DG=[];elle=set() # elle: Steam kimliği olmayan kayıtların Steam'deki karşılıkları
    yeniden=lambda n:re.sub(r'\b(remake|remastered|reimagined)\b','',n,flags=re.I)
    for g in G:
        i=sid(g['id']);x=S.get(i)
        if not i:l=cn.get(nz(g['n']),[])or cn.get(nz(yeniden(g['n'])),[]);x=l[0] if len(l)==1 else None;elle|={a['i'] for a in l}
        e=(g['d'],g['w'],g['k'])
        if x and 'PC' in g['p']:
            if x['cs']:
                d,w,k=donem(x)
                if d:
                    if fark(d,g['d'])>1:g['d'],g['w'],g['k']=d,w,k
                elif i and(g['d'] or g['p']=='PC' and k!='9998' and k!=g['k'] and g['w'] in('Tarih yok',)+tuple(str(y) for y in range(2026,2040))):g['d'],g['w'],g['k']=d,w,k
            elif not x['ea'] and 'Yeni platform' not in g['x'] and cikis(x) and(not g['d'] or tire(cikis(x))<g['d']):
                d=tire(cikis(x))
                if g['p']=='PC' or 0<=(BUGUN-datetime.date.fromisoformat(d)).days<46:g['d'],g['w'],g['k']=d,'',d
        if not g['d'] and g['k']<'9' and g['k']<BUGUN.isoformat():g['w'],g['k']='Tarih yok','9998'
        if e!=(g['d'],g['w'],g['k']):DG.append((g['n'],e[0] or e[1],g['d'] or g['w']))
        if i in sira:
            g['r']=sira[i]
            if sira[i]<=100 and x and uygun(x):g['h']=1
        elif i and 'r' in g and not takvim:g['r']=max(g['r'],len(ist))
    say['takvimde değişen']=len(DG)
    if takvim:yaz('games.json','[\n'+',\n'.join(kisa(g) for g in G)+'\n]');print('yalnız takvim:',len(DG),DG[:20]);return
    # 4) Takvime yeni girenler: en çok beklenen 1000 oyundan bizde olmayanlar. Arşivdeki satırı varsa kimliğiyle taşınır
    var={sid(g['id']) for g in G};gad={nz(g['n']) for g in G};yer={int(q[0]):q for q in R if q[0].isdigit()};YG=[];cik=set()
    for i in ist[:1000]:
        x=S.get(i)
        if i in var or i in elle or not x or not x['cs'] or not uygun(x) or nz(x['n']) in gad:continue
        y,v=turler(x);d,w,k=donem(x);q=yer.get(i);n=ad(x['n']);gl=list(dict.fromkeys(ad(a) for a in x['gl'][:1]+x['yy'][:1]))
        g=dict(id=('e' if q else 's')+str(i),n=n,s=' / '.join(gl),d=d,w=w,k=k,p='PC',x=(lambda s:s[:1].replace('i','İ').upper()+s[1:]+'.' if s else '')(', '.join(dict.fromkeys(TAD[a] for a in y[:3]))),y=y,v=v,r=sira[i],o=q[8] if q and q[8] else sure(y),c=1)
        if sira[i]<=100:g['h']=1
        TT[g['id']]=q[9] if q and q[9] else prof(x);YG.append(g);gad.add(nz(n))
        if q:cik.add(str(i))
    G+=YG;R=[q for q in R if q[0] not in cik];say['takvime giren']=len(YG);say['arşivden takvime taşınan']=len(cik)
    # 4b) PlayStation ve Switch listeleri
    KR=[]
    if konsol:
        ku=lambda n:not(KOTU.search(n) or CP.search(n));KR,KG,KD,KB,ks=KY.isle(json.load(open(konsol)),R,G,TT,(nz,ad,sid,AY,sure,ku,BUGUN,TAD));G+=KG;gad|={nz(g['n']) for g in KG};say.update(ks)
        print('konsol takvim değişen',len(KD),KD[:12]);print('konsol takvime giren',[(g['n'],g['d'] or g['w'],g['p']) for g in KG][::max(1,len(KG)//25)]);print('konsol arşive giren',[(q[1],q[2],q[3],q[4]) for q,_ in KR][::max(1,len(KR)//25)]);print('emin olunamayan',KB[::max(1,len(KB)//25)])
        assert len(KR)<15000 and len(KG)<4000,(len(KR),len(KG))
    # 5) Arşive yeni oyunlar ve ünlenenlerin yeri. Sıra, inceleme sayısı daha çok olan Steam oyunlarının sayısından bulunur
    var|={sid(g['id']) for g in YG};adlar={nz(q[1]) for q in R+[q for q,_ in KR] if not q[0].isdigit()};YN=[]
    for i,x in S.items():
        if i in yer or i in var or not uygun(x):continue
        z=nz(x['n'])
        if z and(z in adlar or x['cs'] and z in gad):continue
        y,v=turler(x);YN.append(([str(i),ad(x['n']),bekleyen(x) if x['cs'] else str(cikis(x) or ''),'a',''.join(HF[a] for a in y),str(x['pc'] or '') if x['r']>=10 else '','','',sure(y),prof(x)],x))
    say['yeni oyun']=len(YN);assert len(YN)<20000,len(YN)
    p=lambda q:(lambda x:-1 if not x or x['cs'] else x['r'])(S.get(int(q[0]))) if q[0].isdigit() else None
    puan=[p(q) for q in R];ss=[k for k,v in enumerate(puan) if v is not None];kucuk=sorted(-puan[k] for k in ss)
    def hedef(r):n=bisect.bisect_left(kucuk,-r);return ss[n] if n<len(ss) else len(R)
    TAS=[]
    for k in ss:
        if puan[k]>=300 and k>200:
            h=hedef(puan[k])
            if h<k*.6:TAS.append((h,k))
    tk={k for _,k in TAS};ekle=[(hedef(x['r'] if not x['cs'] else -1),-x['r'],q) for q,x in YN]+[(h,-puan[k],R[k]) for h,k in TAS];ekle+=[(min(len(R),16000 if l else ILK),0,q) for q,l in KR];ekle.sort(key=lambda a:(a[0],a[1]));say['sırası yükselen']=len(TAS)
    Y=[];e=0
    for k,q in enumerate(R):
        while e<len(ekle) and ekle[e][0]<=k:Y.append(ekle[e][2]);e+=1
        if k not in tk:Y.append(q)
    Y+=[a[2] for a in ekle[e:]];assert len(Y)==len(R)+len(YN)+len(KR);R=Y
    # 6) Bilinenlere etiket, kapak ve Türkçe tanıtım
    TAN=[];yeniler={q[0] for q,_ in YN}
    for k,q in enumerate(R[:ILK]):
        x=S.get(int(q[0])) if q[0].isdigit() else None
        if not x:continue
        if not q[7] and not q[8].startswith('s'):q[7]=','.join(map(str,turler(x)[1][:8]))
        if not q[6] and k<KAPAKLI and x['h']:q[6]='s'+q[0];say['kapak eklenen']+=1
        if k<KAPAKLI and q[0] in yeniler:TAN.append(int(q[0]))
    t=tanitim(TAN+[sid(g['id']) for g in YG]) if TAN or YG else {}
    def tekle(s,i):a=(s.split('|')+['']*4)[:4];a[3]=a[3] or t.get(i,'');return'|'.join(a).rstrip('|')
    for q in R[:KAPAKLI]:
        if q[0].isdigit() and int(q[0]) in t:q[9]=tekle(q[9],int(q[0]))
    for g in YG:TT[g['id']]=tekle(TT[g['id']],sid(g['id']))
    # 7) Kapak adresleri: Steam görseli değiştirince yolu da değişir
    for k,v in list(AD.items()):
        if '/' in v:
            x=S.get(int(v.split('/')[0]));y=x and(x['h2'] or(x['h'] if k[0]=='s' else ''))
            if y and v!=f"{x['i']}/{y}":AD[k]=f"{x['i']}/{y}";say['kapak adresi']+=1
    for i in[int(q[0]) for q in R if q[6][:1]=='s']+[sid(g['id']) for g in G if g.get('c')]:
        x=S.get(i)
        if x:AD[f's{i}']=f"{i}/{x['h2'] or x['h']}"
    # 8) Arka plan görselleri
    B=[json.load(open(f'{O}sahne/{k}.json')) for k in range(512)];b_={g['id'] for g in G if g.get('b')}
    for id in['e'+q[0] for q in R if q[0].isdigit()]+[g['id'] for g in G if sid(g['id']) and g['id'] not in b_]:
        x=S.get(sid(id))
        if not x:continue
        b=B[sahne_no(id)];y='' if 3 in x['ds'] else sahne(x)
        if 3 in x['ds']:b.pop(id,None)
        elif y and b.get(id)!=y:b[id]=y;say['arka plan']+=1
    # 9) Ana sayfanın büyük oyunları: şu an en çok oynananlar ve en çok beklenenler; tarayıcı bunlardan her gün başka bir takım seçer
    eski=Z.get('hv',{});temiz=lambda x:uygun(x) and 1 not in x['ds'] and x['g'][1] and x['g'][1]==x['g'][0].replace('.jpg','_2x.jpg');ilk={q[0] for q in R[:ILK]}
    A=[('e'+str(i),S[i]) for i in P['pop'] if i in S and str(i) in ilk and not S[i]['cs'] and S[i]['r']>=500 and S[i]['pc']>=68 and temiz(S[i]) and 'e'+str(i) not in Z['vit']][:48]
    ad_=set();A=[a for a in A if not(nz(a[1]['n']) in ad_ or ad_.add(nz(a[1]['n'])))]
    bek=sorted((g for g in G if not g.get('b') and g['d'] and g['d']>=BUGUN.isoformat() and(g.get('h') or g.get('r',9999)<=400) and sid(g['id']) in S),key=lambda g:g.get('r',9999))
    A+=[(g['id'],S[sid(g['id'])]) for g in bek if S[sid(g['id'])]['cs'] and temiz(S[sid(g['id'])])][:40]
    def hazir(a):
        i,x=a;y=f"{x['i']}/{x['g'][1]}";e=eski.get(i);r=e[1:] if e and e[0]==y else gorsel(y);return i,r and[y]+r
    with T(6) as t_:HV={i:r for i,r in t_.map(hazir,A) if r}
    assert len(HV)>20,len(HV);Z['hv']=HV;say['ana sayfa havuzu']=len(HV);say['ana sayfaya yeni giren']=len(set(HV)-set(eski))
    # 10) Sayımlar ve yazma
    hp=lambda g,p:any(a.strip().lower().startswith(p.lower()) for a in re.split(r'[,/;]+',g['p']))
    Z['pf']={k:sum(any(c in v for c in q[3]) for q in R)+sum(hp(g,k) for g in G) for k,v in{'PC':'a','PS5':'b','Xbox':'cfim','Switch 2':'d'}.items()}
    tur=[0]*30
    for q in R:
        for c in q[4]:tur[HF.index(c)]+=1
    for g in G:
        for a in g.get('y')or[]:tur[a]+=1
    Z['tur']=tur;Z['n']=len(R);yt=lambda s:s.split('|')[0]
    PR={'e'+q[0] if q[0].isdigit() else q[0]:q[9] for q in R[:ILK]};PR.update(TT);Z['yt']={i:yt(PR[i]) for i in Z['vit']+list(HV)+sorted(b_) if yt(PR.get(i,'')) and yt(PR[i])[0]!='?'}
    assert len(R)+len(G)>=n0+g0 and len({q[0] for q in R})==len(R) and len({g['id'] for g in G})==len(G),(len(R),len(G),n0,g0)
    assert not any('|' in a for q in R for a in q[:9])
    m=-(-(len(R)-ILK)//(Z['k']-1));SN=[0]+[min(ILK+m*k,len(R)) for k in range(Z['k'])]
    for k in range(Z['k']):yaz(f'hepsi/{k}.json','[\n'+',\n'.join(json.dumps('|'.join(q[:9]),ensure_ascii=False) for q in R[SN[k]:SN[k+1]])+'\n]')
    s=-(-(len(R)-8000)//5);S0=[0,8000]+[8000+s*k for k in range(1,5)]+[len(R)];Z['pb']=S0[:6]
    for k in range(6):yaz(f'profil/{k}.json',kisa({'s':[q[9] for q in R[S0[k]:S0[k+1]]],**({'t':TT} if not k else {})}))
    yaz('hepsi/ozet.json',kisa(Z));yaz('games.json','[\n'+',\n'.join(kisa(g) for g in G)+'\n]');yaz('img/b/adres.json',json.dumps(AD,separators=(',',':')))
    for k,b in enumerate(B):yaz(f'sahne/{k}.json',kisa(b))
    print(dict(say));print('arşiv',n0,'→',len(R),'takvim',g0,'→',len(G),'toplam',len(R)+len(G))
    print('takvim örnekleri',DG[:12]);print('takvime girenler',[g['n'] for g in YG[:15]]);print('yeni ünlüler',[q[1] for q,x in sorted(YN,key=lambda a:-a[1]['r'])[:15]])
if __name__=='__main__':
    C=os.path.join(sys.argv[sys.argv.index('--dene')+1],'') if '--dene' in sys.argv else O;ana(sys.argv[1],next((a for a in sys.argv[2:] if a.endswith('.json')),None),'--takvim' in sys.argv)
