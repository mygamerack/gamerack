# net/uyelik.json -> sitedeki uyelik.json: {"t":tarih,"o":{oyun kimliği:[Microsoft ürünü,"TR işaretleri","US işaretleri"]}}. İşaretler: k,p Game Pass konsol/PC; e,f EA Play konsol/PC
import json,re,unicodedata,sys,datetime,os
# Bilgisayarda oyun-kaynak + oyun-sitesi, GitHub deposunda kaynak/ + deponun kendisi
K=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/';O=K+('../' if os.path.exists(K+'../hepsi') else '../oyun-sitesi/')
P=json.load(open(K+'net/uyelik.json'));EL=json.load(open(K+'net/uyelik-el.json'))
RO={'ii':'2','iii':'3','iv':'4','v':'5','vi':'6','vii':'7','viii':'8','ix':'9','xi':'11','xii':'12','xiii':'13','xv':'15','xvi':'16'}
def yal(s):
    s=re.sub('[™®©℠]','',s).replace('&',' and ').replace('’',"'");s=unicodedata.normalize('NFKD',s);s=''.join(c for c in s if not unicodedata.combining(c)).lower()
    s=re.sub(r"'s\b",'s',s);return ' '.join(RO.get(w,w) for w in re.findall(r'\w+',s) if w not in('the','a','and'))
EK=re.compile(r"\s*(\((?:pc|windows|win ?10|xbox[^)]*|game preview|beta|early access|console)\)|\[[^\]]*\]|[-–—:]?\s*\b(?:for|on)\s+(?:pc|windows(?: 1[01])?|xbox(?: (?:one|series x\|s))*)|[-–—:]?\s*(?:xbox one (?:&|and) xbox series x\|s|xbox series x\|s|xbox one|xbox 360|xbox|windows|win ?10|pc)(?: edition| version)?|[-–—:]?\s*(?:standard|digital|launch|base|game preview|cross-?gen|console|deluxe|gold|ultimate|complete|anniversary|definitive|20\d\d|legacy|starter|game pass)\s*(?:edition|bundle|version)|[-–—:]?\s*\(?game preview\)?)\s*$",re.I)
def adlar(n):
    n=re.sub('[™®©]','',n).strip();L=[n]
    for _ in range(4):
        m=EK.sub('',n).strip(' -–—:')
        if m==n or not m:break
        n=m;L.append(n)
    return L
A={}
def ek(i,n,d,s=''):A.setdefault(yal(n),[]).append((i,n,str(d)[:4],s))
for g in json.load(open(O+'games.json')):ek(g['id'],g['n'],g['d'] or g['k'],g['s'])
for z in range(5):
    for x in json.load(open(f'{O}hepsi/{z}.json')):q=x.split('|');ek(('e' if q[0].isdigit() else '')+q[0],q[1],q[2],q[3])
def esle(p):
    for sira,n in enumerate(adlar(p['n'])):
        c=A.get(yal(n))
        if not c:continue
        y=p['d'][:4];y=int(y) if y.isdigit() and 1980<int(y)<2030 else None
        def uz(a):
            z=a[2];return abs(int(z)-y) if y and z.isdigit() else 3
        c=[a for a in c if not(y and a[2].isdigit() and int(a[2])>datetime.date.today().year+1 and int(a[2])<9000 and int(a[2])-y>2)] # aynı adlı, henüz çıkmamış yeni oyun
        if not c:continue
        c=sorted(c,key=lambda a:(uz(a),not a[0].startswith('e')));return c,uz(c[0])
    return None,0
if __name__=='__main__':
    ID={a[0] for L in A.values() for a in L};R={};yok=[];sup=[]
    for i,p in P.items():
        if i in EL:
            for g in EL[i]:
                assert g in ID,(i,g);R.setdefault(g,[]).append((i,p))
            continue
        c,u=esle(p)
        if not c:yok.append((i,p['n'],p['d'][:4],p['b'],p['u'].get('TR',p['u'].get('US'))));continue
        if u>2 and p['d'][:4]!='9998' or len({a[2] for a in c})>1:sup.append((i,p['n'],p['d'][:4],p['b'][:20],[a[:3] for a in c][:4]))
        # Aynı oyunun arşivdeki ikinci kaydı (yılı yok ya da en çok bir yıl farklı, adı birebir aynı) da işaretlenir
        for a in c:
            if a is c[0] or a[1].lower()==c[0][1].lower() and (not a[2] or a[2].isdigit() and c[0][2].isdigit() and abs(int(a[2])-int(c[0][2]))<2):R.setdefault(a[0],[]).append((i,p))
    C={}
    for g,L in R.items():
        # Konsol listesindeki EA oyunları Game Pass'e EA Play üzerinden girer: k yerine yalnız e yazılır
        L.sort(key=lambda x:-len(set(''.join(x[1]['u'].values()))));f=lambda m:''.join(k for k in'kpef' if any(k in u and not(k=='k' and 'e' in u) for u in(p['u'].get(m,'') for _,p in L)))
        t,u=f('TR'),f('US');C[g]=[L[0][0],t]+([u] if u!=t else [])
    for a,b in json.load(open(O+'hepsi/ozet.json'))['es'].items():
        if a in C or b in C:C.setdefault(a,C.get(b));C.setdefault(b,C[a])
    try:eski=len(json.load(open(O+'uyelik.json'))['o'])
    except FileNotFoundError:eski=0
    assert len(C)>eski*.6,('liste beklenmedik biçimde küçüldü',eski,len(C))
    json.dump({'t':datetime.date.today().isoformat(),'o':C},open(O+'uyelik.json','w'),separators=(',',':'),ensure_ascii=False)
    print('eşleşen ürün',sum(map(len,R.values())),'oyun',len(C),'yok',len(yok),'şüpheli',len(sup))
    if len(sys.argv)>1:
        for x in sup if sys.argv[1]=='s' else yok:print(*x,sep=' | ')
