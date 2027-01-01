# Yaklaşan ve en bilinen oyunları arama motorlarının okuyabileceği düz sayfalara çevirir: oyun/<no>/, oyun/, oyun/takvim/<yıl-ay>/, oyun/tur/<tür>/
# Kullanım: python3 -I oyun_yaz.py DEPO YAYIN_ADRESI COMMIT   (konu_yaz.py'den sonra; onun yazdığı sitemap.xml'e ekler). Yazdıkları depoya kaydedilmez.
# Sayfalarda oyun görseli ve mağazaların tanıtım yazıları kullanılmaz; cümleler sitenin kendi verisinden kurulur.
import sys,os,re,json,html,shutil,datetime,collections,unicodedata
from zoneinfo import ZoneInfo
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from konu_yaz import sayfa,SITE,D,AY
e=html.escape;ARSIV=4000;BUGUN=datetime.datetime.now(ZoneInfo('Europe/Istanbul')).date();BG=int(BUGUN.strftime('%Y%m%d'))
HF='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKL'
PL=['PC','PS5','Xbox Series','Switch 2','PS4','Xbox One','Switch','PS3','Xbox 360','Wii U','Wii','PS2','Xbox','GameCube','PS1','N64','Dreamcast','Saturn','SNES','NES','Mega Drive','Master System','3DS','DS','GBA','GBC','Game Boy','PSP','PS Vita','Atari 2600','Android','iOS','Neo Geo','PC Engine','Game Gear','3DO','Sega CD','Diğer']
TUR=['Aksiyon','Macera','RPG','Aksiyon RPG','Souls','JRPG','Açık dünya','Nişancı','Korku','Hayatta kalma','Roguelike','Metroidvania','Platform','Strateji','Simülasyon','İnşa ve yönetim','Çiftlik ve yaşam','Bulmaca','Hikâye odaklı','Görsel roman','Dövüş','Yarış','Spor','Kart','Eşli ve çok oyunculu','MMO','Gizlilik','Ritim','Yaratık toplama','Ulaşım simülatörü']
kucuk=lambda s:' '.join(w if len(w)>1 and w.strip(',').isupper() else w.replace('İ','i').replace('I','ı').lower() for w in s.split(' '))
slug=lambda s:re.sub(r'[^a-z0-9]+','-',unicodedata.normalize('NFKD',kucuk(s).lower().replace('ı','i')).encode('ascii','ignore').decode()).strip('-')
duz=lambda s:re.sub(r'[^a-z0-9]','',unicodedata.normalize('NFKD',s.lower()).encode('ascii','ignore').decode())
yol=lambda i:re.sub(r'^[es](?=\d+$)','',i)
def sayi(n):return f'{n:g}'.replace('.',',')
def saat(n):
    if n<1:return f'{max(5,round(n*12)*5)} dakika'
    return sayi(round(n*2)/2 if n<10 else round(n))+' saat'
def sure(o):
    if not o:return None
    t=o[0]=='~';v=o.lstrip('~')
    if v[0]=='s':return {'t':t,'son':float(v[1:] or 0)}
    a=[float(x) for x in v.split(',') if x];return {'t':t,'a':a} if a and a[0] else None
def tarih(d): # 20270114, 202701, 2027 (metin) -> yazı
    d=d.rstrip('?')
    return f'{int(d[6:8])} {AY[int(d[4:6])-1]} {d[:4]}' if len(d)==8 else f'{AY[int(d[4:6])-1]} {d[:4]}' if len(d)==6 else d
def oku():
    O={};prof=json.load(open(D+'profil/0.json'));H=json.load(open(D+'hepsi/0.json'));ad_=set()
    def kisi(s):q=(s or '').lstrip('?').split('|')+['','',''];return q[1],q[2]
    for x in json.load(open(D+'games.json')): # takvim: tarihi olanlar, en çok beklenen 700 oyun ve elle eklenenler
        i=x['id'];elle=not re.fullmatch(r's\d+',i)
        if not(x['d'] or x.get('r',9e9)<=700 or elle):continue
        y,b=kisi(prof['t'].get(i));y=y or x['s']
        if y==x['s'] and ' / ' in y:y,b=y.split(' / ',1)
        O[yol(i)]={'u':i,'n':x['n'],'d':x['d'].replace('-',''),'w':x['w'],'p':[p for p in x['p'].split(', ') if p],'y':x['y'],'v':x.get('v',[]),'x':x['x'],'s':sure(x['o']),'yap':y,'yay':b,'r':x.get('r',1),'gel':not x['d'] or x['d']>BUGUN.isoformat(),'pc':0}
        ad_.add(duz(x['n']))
    for n,s in enumerate(H[:ARSIV]):
        i,ad,d,p,g,pc,_,v,o=s.split('|');k='e'+i if i.isdigit() else i;gel=d.endswith('?') and not(len(d)==9 and int(d[:8])<=BG)
        if yol(k) in O or gel and duz(ad) in ad_ or d=='?':continue
        y,b=kisi(prof['s'][n]);O[yol(k)]={'u':k,'n':ad.replace('¦','|'),'d':d.rstrip('?'),'w':'','p':[PL[HF.index(c)] for c in p],'y':[HF.index(c) for c in g],'v':[int(c) for c in v.split(',') if c],'x':'','s':sure(o),'yap':y,'yay':b,'r':n+1,'gel':gel,'pc':int(pc or 0)}
    return O
def benzer(O): # ortak etiket ve türlere göre; çok bilinen eşitlikte öne geçer
    T=collections.defaultdict(list)
    for k,g in O.items():
        for t in set(g['v']):T[('v',t)].append(k)
        for t in set(g['y']):T[('y',t)].append(k)
    for k,g in O.items():
        P=collections.Counter()
        for a,l in(('v',g['v']),('y',g['y'])):
            for t in set(l):
                h=T[(a,t)];w=(2 if a=='v' else 1)/(1+len(h)/120)
                for o in h:P[o]+=w
        P.pop(k,None);g['bnz']=[o for o,_ in sorted(P.items(),key=lambda q:(-q[1]*(1+1/(1+O[q[0]]['r']/400))*(1 if O[q[0]]['d'] else .6),q[0]))[:8]]
def ne_zaman(g):
    if g['d']:return tarih(g['d'])
    return g['w'] if g['w'] and g['w']!='Tarih yok' else ''
def cikis(g): # soru ve yanıt cümlesi
    z=ne_zaman(g);n=e(g['n'])
    if not g['gel']:return f'{n} ne zaman çıktı?',f'{n} {"ilk kez " if len(g["p"])>1 else ""}{z} tarihinde çıktı.' if len(g['d'])==8 else f'{n} için kayıtlı çıkış zamanı: {z}.'
    return f'{n} ne zaman çıkacak?',f'{n} için açıklanan çıkış tarihi {z}. Yapımcı tarihi değiştirebilir.' if len(g['d'])==8 else f'{n} için kesin gün açıklanmadı. Beklenen dönem: {z}.' if z else f'{n} için henüz bir çıkış tarihi açıklanmadı.'
ve=lambda l:l[0] if len(l)==1 else ', '.join(l[:-1])+' ve '+l[-1]
def oyun(k,g,O,UY):
    n=e(g['n']);tr=[TUR[i] for i in g['y'][:4]];z=ne_zaman(g);s=g['s'];S=[cikis(g)]
    if g['p']:S.append((f'{n} hangi platformlarda?',f'{n} {"şu platformlar için duyuruldu" if g["gel"] else "şu platformlarda oynanabiliyor"}: {e(ve(g["p"]))}.'))
    sz=''
    if s and not g['gel'] and not s['t']: # tahminî süreler yazılmaz
        if 'son' in s:sz=saat(s['son']) if s['son'] else '';sz and S.append((f'{n} kaç saat sürüyor?',f'{n} belli bir sonu olan bir oyun değil. Oyuncular ortalama {sz} oynuyor.'))
        else:
            a=s['a'];sz=saat(a[0]);c=f'{n} oyununun ana bölümü {sz} sürüyor.'
            if len(a)>1 and a[1]>a[0]:c+=f' Yan işlerle {saat(a[1])}'+(f', her şeyi tamamlamak {saat(a[2])} alıyor.' if len(a)>2 and a[2]>a[1] else ' alıyor.')
            S.append((f'{n} kaç saatte biter?',c))
    uy=UY.get(g['u'],[0,''])[1];ab=[a for a,c in(('Xbox Game Pass (konsol)','k'),('PC Game Pass','p'),('EA Play (konsol)','e'),('EA Play (PC)','f')) if c in uy]
    if ab:S.append((f'{n} Game Pass’te var mı?' if 'k' in uy or 'p' in uy else f'{n} EA Play’de var mı?',f'Evet. Türkiye’de şu aboneliklerle oynanabiliyor: {ve(ab)}. Listeler zamanla değişebilir.'))
    yy=g['yap'] and(f'{e(g["yap"])} yapımı' if g['yap']==g['yay'] or not g['yay'] else f'{e(g["yap"])} tarafından yapılan ve {e(g["yay"])} tarafından yayımlanan')
    giris=f'{n}, {yy+" " if yy else ""}bir oyun.'+(f' Türü: {", ".join(kucuk(t) for t in tr[:3])}.' if tr else '')
    if g['x'] and re.match(r'.{12,}',g['x']):giris+=f' {e(g["x"])}'
    F=[('Çıkış tarihi',e(z) or 'Açıklanmadı'),('Platform',e(', '.join(g['p']))),('Tür',', '.join(f'<a href="/oyun/tur/{slug(t)}/">{t}</a>' for t in tr)),('Yapımcı',e(g['yap'])),('Yayıncı',e(g['yay'])),('Oynama süresi',sz),('Steam’de olumlu',f'%{g["pc"]}' if g['pc'] else ''),('Abonelik',ve(ab) if ab else '')]
    if g['d'][:6] in AYS:F[0]=('Çıkış tarihi',f'<a href="/oyun/takvim/{g["d"][:4]}-{g["d"][4:6]}/">{e(z)}</a>')
    b=''.join(f'<li><a href="/oyun/{o}/">{e(O[o]["n"])}</a><small>{e(ne_zaman(O[o]) or "Tarih yok")}</small></li>' for o in g['bnz'])
    tanim=html.unescape(f'{g["n"]}: '+' '.join(x for x in((f'çıkış tarihi {z}.' if z else 'çıkış tarihi henüz açıklanmadı.'),f'Platformlar: {", ".join(g["p"][:5])}.' if g['p'] else '',f'Oynama süresi {sz}.' if sz else '','Türü, yapımcısı ve benzer oyunlar.') if x))
    L={'@context':'https://schema.org','@type':'VideoGame','name':g['n'],'url':f'{SITE}/oyun/{k}/','applicationCategory':'Game','gamePlatform':g['p'],'genre':tr}
    if len(g['d'])==8:L['datePublished']=f'{g["d"][:4]}-{g["d"][4:6]}-{g["d"][6:]}'
    for a,x in(('author',g['yap']),('publisher',g['yay'])):
        if x:L[a]={'@type':'Organization','name':x}
    bas=g['n']+g['ek']+(' çıkış tarihi ve platformları' if g['gel'] else ' süresi, platformları ve benzer oyunlar' if sz else ' çıkış tarihi ve benzer oyunlar')
    app=f'/#oyun/{g["u"]}'
    G=f'<nav class="m iz"><a href="/oyun/">Oyunlar</a>{" › " + f"""<a href="/oyun/tur/{slug(tr[0])}/">{tr[0]}</a>""" if tr else ""}</nav><h1>{n}</h1><p>{giris}</p><dl>'+''.join(f'<div><dt>{a}</dt><dd>{x}</dd></div>' for a,x in F if x)+f'</dl><p><a class="b ana" href="{app}">{"Takvime ekle" if g["gel"] else "Kütüphanene ekle"}</a></p>'+''.join(f'<h2>{a}</h2><p>{x}</p>' for a,x in S)+(f'<h2>{n} gibi oyunlar</h2><ul class="gl">{b}</ul>' if b else '')+'<p class="m">'+('Oynama süreleri HowLongToBeat oyuncularının ortalamasıdır. ' if sz else '')+'Bilgiler açık kaynaklardan derlenir, kaynak listesi ana sayfanın altındadır. Oyun adları hak sahiplerine aittir.</p>'
    js=json.dumps(L,ensure_ascii=False,separators=(',',':')).replace('<','\\u003c')
    return sayfa(f'/oyun/{k}/',bas,tanim,G,f'<script type="application/ld+json">{js}</script>','article',f'<a class="b ana" href="{app}">Gamerack’te aç</a>')
def yaz(y,h):os.makedirs(D+y,exist_ok=True);open(D+y+'index.html','w').write(h)
AYS=set()
def ana():
    O=oku();benzer(O);M=collections.Counter(g['d'][:6] for g in O.values() if len(g['d'])==8)
    for j in range(18):
        y,a=divmod(BUGUN.year*12+BUGUN.month-1+j,12);AYS.update([f'{y}{a+1:02}'] if M[f'{y}{a+1:02}']>=3 else [])
    say=collections.Counter(g['n'].lower() for g in O.values())
    for g in O.values():g['ek']=f' ({g["d"][:4]}, {g["p"][0]})' if say[g['n'].lower()]>1 and g['d'] and g['p'] else ''
    UY=json.load(open(D+'uyelik.json'))['o'];shutil.rmtree(D+'oyun',ignore_errors=True);U=['/oyun/','/oyun/takvim/']
    for k,g in O.items():
        assert re.fullmatch(r'[a-z0-9-]{1,80}',k),k
        yaz(f'oyun/{k}/',oyun(k,g,O,UY));U.append(f'/oyun/{k}/')
    sat=lambda l,f:'<ul class="gl">'+''.join(f'<li><a href="/oyun/{k}/">{e(O[k]["n"])}</a><small>{f(O[k])}</small></li>' for k in l)+'</ul>'
    dug='<a class="b ana" href="/">Siteyi aç</a>'
    # çıkış takvimi: bu aydan sonraki 18 ay
    AYL=[];y,a=BUGUN.year,BUGUN.month
    for _ in range(18):AYL.append((y,a));y,a=(y+1,1) if a==12 else(y,a+1)
    ayl=[]
    for y,a in AYL:
        l=sorted((k for k,g in O.items() if len(g['d'])==8 and g['d'][:6]==f'{y}{a:02}'),key=lambda k:(O[k]['d'],O[k]['r']))
        if len(l)<3:continue
        ayl.append((y,a,len(l)));ad=f'{AY[a-1]} {y}'
    for j,(y,a,n) in enumerate(ayl):
        l=sorted((k for k,g in O.items() if len(g['d'])==8 and g['d'][:6]==f'{y}{a:02}'),key=lambda k:(O[k]['d'],O[k]['r']));ad=f'{AY[a-1]} {y}'
        yan=''.join(f'<a class="b" href="/oyun/takvim/{q[0]}-{q[1]:02}/">{AY[q[1]-1]} {q[0]}</a>' for q in(ayl[j-1:j] if j else [])+ayl[j+1:j+2])
        yaz(f'oyun/takvim/{y}-{a:02}/',sayfa(f'/oyun/takvim/{y}-{a:02}/',f'{ad} oyun çıkışları',f'{ad} ayında çıkan ve çıkacak {n} oyun: {", ".join(O[k]["n"] for k in sorted(l,key=lambda k:O[k]["r"])[:4])} ve ötekiler. Tarihleri ve platformlarıyla.',f'<nav class="m iz"><a href="/oyun/">Oyunlar</a> › <a href="/oyun/takvim/">Çıkış takvimi</a></nav><h1>{ad} oyun çıkışları</h1><p class="m">{n} oyun. Tarihler yapımcıların açıkladığı günlerdir, değişebilir.</p>'+sat(l,lambda g:f'{tarih(g["d"])} · {e(", ".join(g["p"]))}')+f'<p class="yn">{yan}</p>',dugme=dug));U.append(f'/oyun/takvim/{y}-{a:02}/')
    bekl=sorted((k for k,g in O.items() if g['gel'] and not g['d']),key=lambda k:O[k]['r'])[:120]
    yaz('oyun/takvim/',sayfa('/oyun/takvim/','Oyun çıkış takvimi','Yaklaşan video oyunlarının çıkış tarihleri, ay ay. PC, PS5, Xbox ve Switch oyunları.','<nav class="m iz"><a href="/oyun/">Oyunlar</a></nav><h1>Oyun çıkış takvimi</h1><ul class="gl">'+''.join(f'<li><a href="/oyun/takvim/{y}-{a:02}/">{AY[a-1]} {y}</a><small>{n} oyun</small></li>' for y,a,n in ayl)+'</ul><h2>Kesin günü belli olmayanlar</h2>'+sat(bekl,lambda g:e(ne_zaman(g) or 'Tarih yok')),dugme=dug))
    cik=sorted((k for k,g in O.items() if not g['gel']),key=lambda k:O[k]['r']);tl=[]
    for i,t in enumerate(TUR):
        l=[k for k in cik if i in O[k]['y'][:3]][:100];b=sorted((k for k,g in O.items() if g['gel'] and i in g['y'][:3]),key=lambda k:O[k]['r'])[:30]
        if len(l)<10:continue
        ad=f'{t} oyunları';tl.append((t,len(l)));yaz(f'oyun/tur/{slug(t)}/',sayfa(f'/oyun/tur/{slug(t)}/',f'Popüler {kucuk(ad)}',f'En çok bilinen {len(l)} {kucuk(t)} oyunu ve merakla beklenen yenileri: {", ".join(O[k]["n"] for k in l[:4])} ve ötekiler.',f'<nav class="m iz"><a href="/oyun/">Oyunlar</a></nav><h1>Popüler {kucuk(ad)}</h1>'+sat(l,lambda g:f'{g["d"][:4]} · {e(", ".join(g["p"][:4]))}')+(f'<h2>Beklenenler</h2>{sat(b,lambda g:e(ne_zaman(g) or "Tarih yok"))}' if b else ''),dugme=dug));U.append(f'/oyun/tur/{slug(t)}/')
    yaz('oyun/',sayfa('/oyun/','Oyun arşivi: çıkış tarihleri, süreler ve türler','Popüler ve yaklaşan video oyunlarının çıkış tarihi, platformu, oynama süresi ve benzerleri.','<h1>Oyunlar</h1><p>Yaklaşan ve en bilinen oyunlar. 250 binden fazla oyunun tamamı sitede aranabilir.</p><p class="yn"><a class="b" href="/oyun/takvim/">Çıkış takvimi</a></p><h2>Türler</h2><p class="yn">'+''.join(f'<a class="b" href="/oyun/tur/{slug(t)}/">{t}</a>' for t,_ in tl)+'</p><h2>Yaklaşanlar</h2>'+sat(sorted(sorted((k for k,g in O.items() if g['gel'] and len(g['d'])==8),key=lambda k:O[k]['r'])[:90],key=lambda k:O[k]['d']),lambda g:tarih(g['d']))+'<h2>En bilinenler</h2>'+sat(cik[:200],lambda g:g['d'][:4]),dugme=dug))
    s=open(D+'sitemap.xml').read();assert s.count('</urlset>')==1 and '/oyun/' not in s
    open(D+'sitemap.xml','w').write(s.replace('</urlset>',''.join(f'<url><loc>{SITE}{u}</loc></url>\n' for u in U)+'</urlset>'));print(len(O),'oyun,',len(U),'adres')
if __name__=='__main__':ana()
