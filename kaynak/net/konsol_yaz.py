# Konsol listelerini (konsol_al.py) arşive ve takvime işler; veri_yaz.py çağırır
import re,datetime,collections
TUR='action-adventure:0,1|action adventure:0,1|action role:3|action rpg:3|arpg:3|soulslike:4|souls-like:4|jrpg:5|tactical role:2,13|tactical rpg:2,13|srpg:2,13|role-playing:2|role playing:2|rpg:2|shoot \'em up:7|first-person shooter:7|third-person shooter:7|fps:7|tps:7|shmup:7|shooter:7|run and gun:7|bullet h:7|survival horror:8|horror:8|survival:9|roguelike:10|roguelite:10|rougelike:10|metroidvania:11|platform:12|strategy:13|tactic:13|rts:13|4x:13|tower defense:13|auto battler:13|tbs:13|tbt:13|rtt:13|turn-based:13|cms:15|city:15|dungeon:2|rogue-like:10|otome:19|dccg:23|moba:24|multiplayer online battle:24|hidden object:17|nonogram:17|pca:1|city-build:15|construction and management:15|management:15|tycoon:15|life sim:16|farm:16|cozy:16|dating sim:19|sandbox:6|open world:6|open-world:6|simulat:14|sim:14|puzzle:17|visual novel:19|vn:19|interactive:18|narrative:18|fighting:20|brawler:20|beat \'em up:20|hack and slash:0|racing:21|kart:21|vehicular:21|sport:22|golf:22|football:22|wrestling:22|card:23|deck:23|party:24|co-op:24|battle royale:24,7|mmo:25|stealth:26|rhythm:27|music:27|monster:28|monster-taming:28|adventure:1|action:0'.split('|')
TUR=[(a.rsplit(':',1)[0],[int(x) for x in a.rsplit(':',1)[1].split(',')]) for a in TUR]
def turler(s):
    o=[]
    for g in re.split(r'[,/]',s.lower()):
        for k,v in TUR:
            if re.search(r'\b'+re.escape(k),g):o+=[x for x in v if x not in o];break
    return o[:4]
ONEK={'b':'cps5','e':'cps4','d':'cswitch2','g':'cswitch'};YAZI=[('a','PC'),('b','PS5'),('c','Xbox'),('d','Switch 2'),('g','Switch'),('e','PS4')]
kel=lambda n:' '.join(sorted(x for x in re.findall(r'[a-z0-9]+',re.sub(r"['’`.]",'',n.lower())) if x not in('the','a','of','and','edition')))
SRM=re.compile(r'\s*[-–—:]?\s*\b(\w+ )?Edition$',re.I)
temiz=lambda n:re.sub(r'\s+',' ',re.sub(r'\s*\((JP|WW|NA|EU|PAL|US|UK|AS|KR|CN|AU|TW|OC)\b[^)]*\)|\s*[-–—]\s*Deluxe Edition$','',re.sub(r'\s*[-–—:(]*\s*\b(nintendo switch 2 edition|nintendo switch edition|for nintendo switch|switch 2 edition|ps5 version)\b\)?','',n,flags=re.I),flags=re.I)).strip(' -–—:')
def son(t): # dönemin son günü
    if len(t)==10:return t
    y=int(t[:4]);m=12 if len(t)==4 else int(t[6])*3 if t[5]=='Q' else int(t[5:]);return(datetime.date(y+(m==12),m%12+1,1)-datetime.timedelta(1)).isoformat()
def isle(K,R,G,TT,yard):
    nz,ad,sid,AY,sure,uygunad,BUGUN,TAD=yard;B=BUGUN.isoformat();say=collections.Counter();M={}
    for n,gl,yy,tr,p,l in K:
        n=temiz(ad(n).replace('‡',''));k=nz(n)
        if n.startswith('Untitled'):continue
        if not k or not uygunad(n):continue
        m=M.setdefault(k,dict(n=n,gl=[],yy=[],tr='',p={},l=''))
        for a,b in((m['gl'],gl),(m['yy'],yy)):a+=[x for x in(y.strip() for y in ad(b).split(',')) if x and x not in a and not re.fullmatch(r'TB[AD]|Unknown|Inc\.?|Ltd\.?|LLC',x)]
        m['tr']=m['tr'] or tr;m['l']=m['l'] or l
        for h,t in p.items():
            e=m['p'].get(h,'')
            if t and(not e or e=='?' or len(t)>len(e) and t!='?'):m['p'][h]=t
            elif h not in m['p']:m['p'][h]=t
    RI=collections.defaultdict(list);GI=collections.defaultdict(list)
    for q in R:RI[nz(q[1])].append(q)
    for g in G:GI[nz(g['n'])].append(g)
    # adı biraz farklı yazılmış aynı oyunlar: sözcük sırası, "/" ile eklenmiş ikinci dil, "… Edition"
    RK=collections.defaultdict(list);GK=collections.defaultdict(list)
    for A,I in((R,RK),(G,GK)):
        for x in A:
            n=x[1] if I is RK else x['n'];z=kel(n)
            if ' ' in z:I[z].append(x)
    st=lambda L:{nz(re.sub(r'\b(inc|ltd|llc|co|games?|studios?|entertainment|interactive|software)\b\.?','',x,flags=re.I)) for x in L}-{''}
    def donem(t):
        if t in('','?'):return'','Tarih yok','9998'
        if len(t)==10:return t,'',t
        y=t[:4];return'',y if len(t)==4 else f"{y} {['ilk','ikinci','üçüncü','son'][int(t[6])-1]} çeyrek" if t[5]=='Q' else f'{AY[int(t[5:])-1]} {y}',son(t)
    cikti=lambda t:bool(t) and t!='?' and(len(t)==10 and t<=B or len(t)==7 and t[5]!='Q' and son(t)<B)
    fark=lambda a,b:abs((datetime.date.fromisoformat(a)-datetime.date.fromisoformat(b)).days)
    var={q[0] for q in R}|{g['id'] for g in G};YR=[];YG=[];DG=[];BE=[]
    def kimlik(o,n):
        s=re.sub(r'[^a-z0-9]','',nz(n))[:28];s=s or 'x'+format(sum(ord(c)*(i+7) for i,c in enumerate(n))%10**8,'d');i=o+s;k=2
        while i in var:i=f'{o}{s}{k}';k+=1
        var.add(i);return i
    for k,m in M.items():
        C=[t for t in m['p'].values() if cikti(t)];ilk=min(C) if C else '';gel=sorted((son(t),t) for t in m['p'].values() if t not in('','?') and not cikti(t) and son(t)>B);tk=st(m['gl']+m['yy'])
        # takvimdeki oyun
        es=bool(GI.get(k) or RI.get(k));kk=kel(m['n']);tb=nz(SRM.sub('',m['n']));bul=lambda I,J:[] if es else J.get(kk,[])or(I.get(tb,[]) if tb!=k and len(tb)>3 else [])
        gs=GI.get(k,[])or bul(GI,GK)
        if gs:
            g=gs[0];p={h.strip() for h in g['p'].split(',')} if g['p'] else set();y=[a for h,a in YAZI if a not in p and h in m['p'] and h!='a' and(m['p'][h]!='')]
            # yalnızca konsol sürümü beklenen eski oyunlarda platform eklenmez
            if y and('PC' in p or not sid(g['id'])):g['p']=', '.join([a for _,a in YAZI if a in p or a in y]+[a for a in p if a not in dict(YAZI).values()]);say['takvimde platform']+=1
            if not('PC' in p and sid(g['id'])):
                t=[m['p'][h] for h,a in YAZI if h in m['p'] and(a in p or not p)];z=[x for x in t if x not in('','?')];e=(g['d'],g['w'],g['k'])
                if z:
                    f=[a for a in z if son(a)>=B];x=min(f,key=lambda a:(son(a),a)) if f else max(z);d,w,kk=donem(x);yeni=not d or d>=B or fark(d,B)<150
                    if not yeni:pass
                    elif d and not g['d'] or d and g['d'] and fark(d,g['d'])>1 and(g['d']>=B or d>=B):g['d'],g['w'],g['k']=d,w,kk
                    elif not d and not g['d'] and kk>=B and(g['k']=='9998' or g['w'].isdigit() and kk>g['k']):g['w'],g['k']=w,kk
                if e!=(g['d'],g['w'],g['k']):DG.append((g['n'],e[0] or e[1],g['d'] or g['w']))
            continue
        # arşivdeki oyun
        rs=RI.get(k,[])or bul(RI,RK)
        if rs:
            def not_(q):
                f=q[9].split('|')+['']*3;o=len(tk&st(re.split(r',\s*',f[1]+', '+f[2])));y=q[2][:4];h=set(q[3])&set(m['p']);u=abs(int(y)-int(ilk[:4])) if y.isdigit() and ilk else 1 if not y.isdigit() else 9
                return(3 if o else 0)+(2 if h else 0)+(1 if u<=1 else 0),-u
            q=max(rs,key=not_)
            if not_(q)[0]==0 and es:BE.append(m['n']);continue
        if rs and not_(q)[0]:
            y={h for h,t in m['p'].items() if h!='a' and h not in q[3] and cikti(t)}
            if y:q[3]=''.join(sorted(set(q[3])|y,key=str.swapcase));say['arşivde platform']+=1
            if not q[0].isdigit():
                if ilk and(not q[2] or q[2].endswith('?')):q[2]=ilk.replace('-','');say['arşivde tarih']+=1
                if not q[4] and m['tr']:q[4]=''.join('abcdefghijklmnopqrstuvwxyzABCD'[i] for i in turler(m['tr']))
                if not q[9].strip('|'):q[9]='|'+ad(', '.join(m['gl'][:4]))+'|'+ad(', '.join(m['yy'][:4])) if m['gl'] or m['yy'] else q[9]
            continue
        y=turler(m['tr']);h=next((c for c in'bdeg' if c in m['p']),None)
        if not h:continue
        if ilk:
            d=ilk.replace('-','');pl=''.join(sorted((c for c,t in m['p'].items() if cikti(t)),key=str.swapcase));h=next((c for c in'bdeg' if c in pl),h)
            q=[kimlik(ONEK[h]+'-',m['n']),m['n'],d,pl,''.join('abcdefghijklmnopqrstuvwxyzABCD'[i] for i in y),'','','',sure(y),('|'+', '.join(m['gl'][:4])+'|'+', '.join(m['yy'][:4])).rstrip('|')];YR.append((q,m['l'] and 'Archives' not in m['n'] and 'Neo Geo' not in m['n']))
        elif gel or m['p'].get('d')=='?' or m['p'].get('b')=='?' and m['l']: # tarihi belirsiz eski kuşak oyunların çoğu iptal; alınmaz
            d,w,kk=donem(gel[0][1] if gel else '?');s=' / '.join(dict.fromkeys(m['gl'][:2] and [', '.join(m['gl'][:2])]+([', '.join(m['yy'][:2])] if m['yy'] else []) or m['yy'][:1]));x=', '.join(dict.fromkeys(TAD[a] for a in y[:3]))
            g=dict(id=kimlik('w',m['n']),n=m['n'],s=s,d=d,w=w,k=kk,p=', '.join(a for c,a in YAZI if c in m['p']),x=x[:1].replace('i','İ').upper()+x[1:]+'.' if x else '',y=y,o=sure(y),r=8000 if m['l'] else 9000,ni=1);YG.append(g);TT[g['id']]=('|'+', '.join(m['gl'][:4])+'|'+', '.join(m['yy'][:4])).rstrip('|')
    say['konsol: arşive yeni']=len(YR);say['konsol: takvime yeni']=len(YG);say['adı aynı, emin olunamayan']=len(BE)
    return YR,YG,DG,BE,say
