# Her gün haber.json'u üretir: sitenin kendi verisinden çıkan haberler (tarih değişti, çıktı, takvime eklendi, Game Pass'e geldi),
# PlayStation Blog ve Xbox Wire'ın kendi haber akışı ile yapımcıların resmî Steam duyurularının başlığı ve bağlantısı (metni ve görseli alınmaz) ve günün anketi.
# Kullanım: haber.py steam.jsonl [eski dosyaların klasörü]
import json,os,re,sys,subprocess,datetime,random,time,html,unicodedata,email.utils
from concurrent.futures import ThreadPoolExecutor as T
N=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,N)
from veri_yaz import O,gun,tire,uygun,cikis,ad
SIM=int(time.time());B=datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=3))).date()
oku=lambda p,y=None:json.load(open(p)) if os.path.exists(p) else y
def olay(i,dil):
    r=subprocess.run(['curl','-s','--compressed','-m','25',f'https://store.steampowered.com/events/ajaxgetadjacentpartnerevents/?appid={i}&count_before=0&count_after=5&l={dil}'],capture_output=True).stdout
    try:return json.loads(r).get('events')or[]
    except Exception:return[]
ISTEMEZ=re.compile(r'hot ?fix|patch ?note|\bsales?\b|\bbundle\b|discount|% off|livestream|live stream|broadcast|known issue|maintenance|server status|weekly|\bv?\d+\.\d+\.\d+|steam award|nominat|indirim|merch|account restriction|emergency|playtest sign',re.I)
EMO=re.compile('[\U0001F000-\U0001FAFF\u2190-\u21ff\u2300-\u27bf\u2b00-\u2bff\ufe0f\u200d\U000E0020-\U000E007F]')
sade=lambda s:re.sub(r'\s+',' ',EMO.sub(' ',s)).strip(' |-–:')
CJK=re.compile('[\u0400-\u04ff\u0e00-\u0e7f\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]')
UYMAZ=re.compile(r'taboo|hentai|sex|nsfw|lewd|erotic|porn|succubus|waifu',re.I)
def duyurular(L):
    def al(a):
        i,id,n=a;o=[]
        for e in olay(i,'turkish'):
            b=sade(e['announcement_body']['headline']);t=e['rtime32_start_time']
            if e['event_type'] in(10,13,14,15,28,35) and SIM-12*86400<t<=SIM and 8<len(b)<140 and not ISTEMEZ.search(b):o.append((t,i,id,n,b,e['gid'],e['event_type']))
        return max(o,default=None,key=lambda x:(x[6] in(10,14),x[0]))
    with T(4) as t:R=[x for x in t.map(al,L) if x]
    Y=[]
    for t,i,id,n,b,gid,tip in R:
        en=b
        if re.search(r'[ğışİŞĞçöü]',b) or CJK.search(b):en=next((sade(e['announcement_body']['headline']) for e in olay(i,'english') if e['gid']==gid),b)
        if CJK.search(en):continue
        if CJK.search(b):b=en
        y=dict(k='s',g=id,n=n,t=t,b=b,u=f'https://store.steampowered.com/news/app/{i}/view/{gid}')
        if en!=b:y['be']=en
        if tip in(10,14):y['o']=1
        Y.append(y)
    return Y
# Platformların kendi yayımladığı haber akışı: yalnız başlık, tarih ve bağlantı okunur. Akış vermeyen ya da izin vermeyen site buraya eklenmez
BLOG=dict(ps=('https://blog.playstation.com/feed/',r'https://blog\.playstation\.com/20\d\d/[\w/%.-]+'),xb=('https://news.xbox.com/en-us/feed/',r'https://news\.xbox\.com/en-us/20\d\d/[\w/%.-]+'))
BIST=re.compile(r'podcast|\bsale\b|savings|\bdeals?\b|share of the week|\bonly\)|greetings|gift guide|accessor|giveaway|sweepstake|wallpaper|available for pre|next week on xbox|free play days|controller|^\[|\bhow to\b|trivia|holiday|strangest job',re.I)
duz=lambda s:re.sub(r'[^a-z0-9]+',' ',unicodedata.normalize('NFKD',s.replace('’','').replace("'",'')).encode('ascii','ignore').decode().lower()).strip()
def bloglar(AD,S,tk):
    K={} # aynı adı taşıyan kayıtlardan en tanınanı
    for i,n in AD.items():
        x=S.get(sayi(i));r=x['r'] if x else 0
        if i in tk or r>=200:
            d=duz(n);v=(i in tk,r)
            if len(d)>3 and(d not in K or K[d][0]<v):K[d]=(v,i)
    def tam(c,b): # "God of War Laufey", "God of War" değildir: adın ardından sayı ya da (başlık düz yazılmışsa) başka bir özel ad geliyorsa o oyun sayılmaz
        b=unicodedata.normalize('NFKD',b).encode('ascii','ignore').decode();m=re.search('[^a-zA-Z0-9]*'.join(map(re.escape,c.split()))+r"(?:['’]?s)?( [A-Z0-9][\w.]*)",b);k=re.findall(r'\b[a-zA-Z]{4,}',b)
        m=m or re.search('(?i:'+'[^a-zA-Z0-9]*'.join(map(re.escape,c.split()))+r")(?:s)?( [A-Z0-9][\w.]*)",b)
        return not(m and(re.fullmatch(r' ([0-9]+|[IVX]+)\.?',m[1]) or sum(w[0].isupper() for w in k)<.75*len(k)))
    def bul(b,kat):
        for c in sorted({duz(c) for c in kat},key=len,reverse=True): # yazının etiketi oyunun adıysa kesin eşleşir
            if c in K and c not in DEGIL and tam(c,b) and(' '.join(duz(b).split()).find(c)>=0 or len(c)>9):return K[c][1]
        l=[' '.join(w[i:j]) for w in(duz(b).split(),duz(re.sub(r"['’]s\b",'',b)).split()) for i in range(len(w)) for j in range(i+2,min(len(w),i+9)+1)]
        return next((K[x][1] for x in sorted(l,key=len,reverse=True) if len(x)>8 and x in K and x not in DEGIL and tam(x,b)),'')
    Y=[]
    for f,(u,iz) in BLOG.items():
        for s in(1,2,3):
            r=subprocess.run(['curl','-sL','--compressed','-m','25','-A','Mozilla/5.0 (compatible; rss-reader/1.0)',u+(f'?paged={s}' if s>1 else '')],capture_output=True).stdout.decode('utf8','replace')
            for x in re.findall(r'<item[ >].*?</item>',r,re.S):
                al=lambda t:[html.unescape(re.sub(r'<!\[CDATA\[|\]\]>','',a)).strip() for a in re.findall(f'<{t}>(.*?)</{t}>',x,re.S)]
                try:b=sade(html.unescape(al('title')[0]));l=al('link')[0].split('?')[0];t=int(email.utils.parsedate_to_datetime(al('pubDate')[0]).timestamp())
                except Exception:continue
                if not re.fullmatch(iz,l) or not SIM-30*86400<t<=SIM+3600 or not 8<len(b)<160 or BIST.search(b) or CJK.search(b):continue
                g=bul(b,al('category'));Y.append(dict(k='b',f=f,g=g,n=AD[g] if g and duz(AD[g]) in duz(b) else '',t=min(t,SIM),b=b,u=l))
    return Y
DEGIL={'playstation plus','game of the year','great games','holiday sale','state of play','game pass','xbox game pass','playstation 5','the winners','dualsense','playstation store'}
# --- günün anketi
GENEL=[
 ('Oyunlarını en çok nerede oynuyorsun?','Where do you play most?',[('PC','PC'),('PlayStation','PlayStation'),('Xbox','Xbox'),('Switch','Switch')]),
 ('Yeni bir oyunu ne zaman alırsın?','When do you buy a new game?',[('Çıktığı gün','On day one'),('İlk indirimde','On the first sale'),('Yıllar sonra','Years later'),('Abonelikten oynarım','I play it on a subscription')]),
 ('Bir oyunda en çok neye önem verirsin?','What matters most to you in a game?',[('Hikâye','Story'),('Oynanış','Gameplay'),('Görüntü','Graphics'),('Arkadaşlarla oynamak','Playing with friends')]),
 ('Hangi zorlukta oynarsın?','Which difficulty do you play on?',[('Kolay','Easy'),('Normal','Normal'),('Zor','Hard'),('En zoru','The hardest one')]),
 ('Başladığın oyunları bitirir misin?','Do you finish the games you start?',[('Hepsini bitiririm','All of them'),('Çoğunu','Most of them'),('Yarısını','About half'),('Neredeyse hiçbirini','Hardly any')]),
 ('Haftada kaç saat oynuyorsun?','How many hours a week do you play?',[('5 saatten az','Under 5 hours'),('5-10 saat','5-10 hours'),('10-20 saat','10-20 hours'),('20 saatten çok','Over 20 hours')]),
 ('Tek başına mı, birlikte mi?','Solo or together?',[('Hep tek başıma','Always solo'),('Çoğunlukla tek başıma','Mostly solo'),('Çoğunlukla arkadaşlarla','Mostly with friends'),('Çevrimiçi yabancılarla','Online with strangers')]),
 ('Bir oyun ideal olarak kaç saat sürmeli?','How long should a game ideally be?',[('10 saatten kısa','Under 10 hours'),('10-25 saat','10-25 hours'),('25-60 saat','25-60 hours'),('Hiç bitmesin','It should never end')]),
 ('Altyazı mı, dublaj mı?','Subtitles or dubbing?',[('Yalnız altyazı','Subtitles only'),('Kendi dilimde dublaj','Dubbing in my language'),('İkisi birden','Both'),('Fark etmez','I don’t mind')]),
 ('Yan görevlerle aran nasıl?','How do you feel about side quests?',[('Hepsini yaparım','I do them all'),('Güzel olanları','Only the good ones'),('Yalnız ana hikâye','Main story only'),('Ana hikâyeyi unuturum','I forget the main story')]),
 ('Kumanda mı, klavye ve fare mi?','Controller or mouse and keyboard?',[('Kumanda','Controller'),('Klavye ve fare','Mouse and keyboard'),('Oyuna göre değişir','Depends on the game'),('Dokunmatik ekran','Touch screen')]),
 ('Fotoğraf modunu kullanır mısın?','Do you use photo mode?',[('Her oyunda','In every game'),('Ara sıra','Now and then'),('Bir kez denedim','I tried it once'),('Hiç','Never')]),
]
TUR=[(0,'Aksiyon','action'),(2,'RPG','RPG'),(6,'Açık dünya','open-world'),(7,'Nişancı','shooter'),(8,'Korku','horror'),(9,'Hayatta kalma','survival'),(10,'Roguelike','roguelike'),(13,'Strateji','strategy'),(17,'Bulmaca','puzzle'),(12,'Platform','platformer'),(21,'Yarış','racing'),(15,'İnşa ve yönetim','building and management')]
HF='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKL'
sayi=lambda i:int(i[1:]) if i[:1] and i[0] in'se' and i[1:].isdigit() else 0
def gorsel(S,id): # geniş sahne görselinin yolu; yoksa ekran görüntüsü
    x=S.get(sayi(id));g=x and x['g'];y=g and (g[0] or (g[2][0] if g[2] else ''));return f"{x['i']}/{y}" if y and re.fullmatch(r'[\w./-]+',y) else ''
def anket(d,R,G,S):
    z=random.Random('gamerack'+d.isoformat());n=(d-datetime.date(2027,1,1)).days;c=lambda l:[dict(g=i,tr=a,en=a) for i,a in l];kim='g'+d.isoformat();unlu=[q for q in R[:1200] if q[0].isdigit() and int(q[0]) in S and uygun(S[int(q[0])]) and 1 not in S[int(q[0])]['ds']]
    bek=sorted((g for g in G if g.get('r',9999)<=300 and g['k']>=d.isoformat()),key=lambda g:g['r'])
    def yakin():
        l=sorted((g for g in G if g['d'] and d.isoformat()<=g['d']<=(d+datetime.timedelta(40)).isoformat()),key=lambda g:(not g.get('h'),g.get('r',9999)))[:10]
        return dict(id=kim,tr='Yakında çıkacaklardan hangisini oynayacaksın?',en='Which of these upcoming games will you play?',s=c([(g['id'],g['n']) for g in z.sample(l,4)])) if len(l)>=4 else genel()
    bek=[g for g in bek if gorsel(S,g['id'])]
    def bekle():return dict(id=kim,tr='Hangisini daha çok bekliyorsun?',en='Which one are you waiting for most?',s=c([(g['id'],g['n']) for g in z.sample(bek[:60],4)])) if len(bek)>20 else genel()
    def tur():
        i,a,b=TUR[n//5%len(TUR)];l=[q for q in unlu if HF[i] in q[4][:3]][:24]
        return dict(id=kim,tr=f'{a} türünün en iyisi hangisi?',en=f'Which is the best {b} game?',s=c([('e'+q[0],q[1]) for q in z.sample(l,4)])) if len(l)>=8 else genel()
    def ikili():
        a=z.choice(unlu[:150]);l=[q for q in unlu[:400] if q is not a and q[4][:1]==a[4][:1]] or unlu[:150];return dict(id=kim,tr='Hangisi daha iyi?',en='Which one is better?',s=c([('e'+q[0],q[1]) for q in(a,z.choice([x for x in l if x is not a]))]))
    def genel():a,b,s=GENEL[n//5*2%len(GENEL) if n%5==1 else (n//5*2+1)%len(GENEL)];return dict(id=kim,tr=a,en=b,s=[dict(tr=x,en=y) for x,y in s])
    return [bekle,genel,tur,yakin,ikili][n%5]()
def ana(dosya,eski):
    with open(dosya) as f:P=json.loads(f.readline());S={x['i']:x for x in map(json.loads,f)}
    G=json.load(open(O+'games.json'));R=[x.split('|') for x in json.load(open(O+'hepsi/0.json'))];Z=json.load(open(O+'hepsi/ozet.json'));UY=json.load(open(O+'uyelik.json'))['o'];H=oku(O+'haber.json',dict(h=[],a=[]))
    G0={g['id']:g for g in oku(eski+'/games.json',G)};U0=oku(eski+'/uyelik.json',dict(o=UY))['o'];tk={g['id']:g for g in G};AD={('e'+q[0] if q[0].isdigit() else q[0]):q[1] for q in R};AD|={g['id']:g['n'] for g in G};Y=[]
    sid=lambda i:int(i[1:]) if i[:1] and i[0] in'se' and i[1:].isdigit() else 0;onem=lambda g:0 if g.get('b') else g.get('r',9999) if not g.get('h') else min(g.get('r',50),100);iyi=lambda g:not sid(g['id']) or sid(g['id']) in S and uygun(S[sid(g['id'])])
    ta=[];yn=[]
    for g in G:
        e=G0.get(g['id'])
        if not iyi(g):continue
        if e is None:
            if onem(g)<=3000 and(g['d']>=B.isoformat() or not g['d'] and g['k']<'9'):yn.append((onem(g),dict(k='d',g=g['id'],n=g['n'],t=SIM,y=g['d'] or g['w'])))
        elif(e['d'],e['w'])!=(g['d'],g['w']) and onem(g)<=3000 and(g['d']>=B.isoformat() or not g['d'] and g['k']<'9'):ta.append((onem(g),dict(k='t',g=g['id'],n=g['n'],t=SIM,e=e['d'] or e['w'],y=g['d'] or g['w'],**({'r':1} if e['k']<'9' and g['k']>e['k'] else {}))))
    Y+=[x for _,x in sorted(ta,key=lambda a:a[0])[:10]]+[x for _,x in sorted(yn,key=lambda a:a[0])[:8]]
    # yeni çıkanlar: takvimin önemlileri ya da kısa sürede çok oynananlar
    ck=[]
    for i,x in S.items():
        if x['cs'] or not x['d'] or not SIM-14*86400<x['d']<=SIM or x['o'] and x['d']-x['o']>40*86400 or not uygun(x):continue
        id=next((k for k in(f's{i}',f'e{i}') if k in AD),None);g=tk.get(id)
        if id and(x['r']>=150 or g and onem(g)<=300):ck.append((-x['r'],dict(k='c',g=id,n=AD[id],t=x['d'],**({'pc':x['pc']} if x['r']>=150 and x['pc'] else {}))))
    Y+=[x for _,x in sorted(ck,key=lambda a:a[0])[:12]]
    for g in G:
        if not sid(g['id']) and g['d'] and 0<=(B-datetime.date.fromisoformat(g['d'])).days<=2 and g.get('h'):Y.append(dict(k='c',g=g['id'],n=g['n'],t=int(datetime.datetime.fromisoformat(g['d']+'T09:00+03:00').timestamp())))
    gp=[(i,v) for i,v in UY.items() if i in AD and set(v[1])&set('kp') and not(i in U0 and set(U0[i][1])&set('kp'))];sira={k:n for n,k in enumerate(AD)}
    Y+=[dict(k='p',g=i,n=AD[i],t=SIM) for i,v in sorted(gp,key=lambda a:sira[a[0]])[:10]]
    # bir haftaya kadar çıkacak, beklenen oyunlar
    yk=[g for g in G if g['d'] and 1<=(datetime.date.fromisoformat(g['d'])-B).days<=7 and iyi(g) and(onem(g)<=300 or g.get('h'))]
    Y+=[dict(k='y',g=g['id'],n=g['n'],t=SIM,y=g['d']) for g in sorted(yk,key=onem)[:12]]
    Y+=bloglar(AD,S,tk)
    # resmî duyurular
    L=[];gor=set()
    for i in P['pop'][:110]+[sid(k) for k in Z.get('hv',{})]+[sid(g['id']) for g in sorted(G,key=onem)[:90]]:
        id=next((k for k in(f's{i}',f'e{i}') if k in AD),None)
        if i and i not in gor and id and i in S and uygun(S[i]):gor.add(i);L.append((i,id,AD[id]))
    Y+=sorted(duyurular(L),key=lambda a:-a['t'])
    Y=[x for x in Y if not UYMAZ.search(x['n']+' '+x.get('b',''))]
    # birleştir: aynı haber ikinci kez girmez; gün başına en çok 9 duyuru; 45 gün ve 150 haber tutulur
    an=lambda x:(x['k'],x['g'],x.get('u') or x.get('y',''));v={an(x) for x in H['h']};y=[x for x in Y if an(x) not in v];H['h']=sorted(H['h']+y,key=lambda x:-x['t']);say={};o=[]
    for x in H['h']:
        if x['t']<SIM-45*86400 or x['g'] not in AD and x['k']!='b' or x['k']=='y' and(x['y']<=B.isoformat() or tk.get(x['g'],{}).get('d')!=x['y']):continue
        d=(x['k'],x['t']//86400);say[d]=say.get(d,0)+1
        if x['k']!='s' or say[d]<=9:o.append(x)
    H['h']=o[:150];A={a['id']:a for a in H['a']}
    for k in range(-1,2): # yarının anketi de hazır durur: saat farkı ya da bir günlük aksama siteyi anketsiz bırakmaz
        d=B+datetime.timedelta(k)
        if 'g'+d.isoformat() not in A:A['g'+d.isoformat()]=anket(d,R,G,S)
    # her çalışmada: görsel yolu (m) ve önem (p: Steam yorum sayısı, çıkmamış oyunda beklenme sırasından)
    for h in H['h']:
        x=S.get(sid(h['g']));g=tk.get(h['g'],{});h['m']=gorsel(S,h['g']) if h['g'] else '';h['p']=15000 if not h['g'] else max(x['r'] if x else 0,600000//(g['r']+3) if 'r' in g else 0,20000 if g.get('h') else 0,sid(h['g'])==0 and h['k']=='p' and 3000 or 0)
    for a in A.values():
        for o in a['s']:
            if o.get('g'):o['m']=gorsel(S,o['g'])
    H['a']=sorted(A.values(),key=lambda a:a['id'],reverse=True)[:40];H['t']=SIM
    with open(O+'haber.json','w') as f:f.write('{"t":%d,"h":[\n'%SIM+',\n'.join(json.dumps(x,ensure_ascii=False,separators=(',',':')) for x in H['h'])+'\n],"a":[\n'+',\n'.join(json.dumps(x,ensure_ascii=False,separators=(',',':')) for x in H['a'])+'\n]}')
    open(O+'gundem.json','w').write(open(O+'haber.json').read()) # aynı dosyanın öbür adresi: haber.json açılmayan tarayıcı bunu okur
    import collections;print('yeni',len(y),collections.Counter(x['k'] for x in H['h']));[print(x) for x in H['h'][:400:max(1,len(H['h'])//30)]];[print(a) for a in H['a'][:4]]
if __name__=='__main__':ana(sys.argv[1],sys.argv[2] if len(sys.argv)>2 else '/yok')
