# PlayStation ve Switch oyunları: İngilizce Vikipedi'nin açık listelerinden ad, yapımcı, tür, platform ve çıkış tarihi (yalnızca bilgi; metin ve görsel alınmaz).
# Kullanım: konsol_al.py konsol.json   Her kayıt: [ad, yapımcı, yayıncı, tür, {platform:tarih}, madde adı]  tarih: 2027-03-18 | 2027-03 | 2027-Q1 | 2027 | ?
import json,subprocess,time,re,sys,html,datetime
def api(**p):
    for n in range(40):
        a=['curl','-s','--compressed','-m','50','-D','/dev/stderr','-A','oyun-listesi-guncelleyici/1.0','-G','https://en.wikipedia.org/w/api.php']
        for k,v in dict(p,format='json',formatversion='2',maxlag='5').items():a+=['--data-urlencode',f'{k}={v}']
        r=subprocess.run(a,capture_output=True)
        try:
            d=json.loads(r.stdout)
            if 'error' not in d:return d
        except Exception:pass
        m=re.search(rb'retry-after: *(\d+)',r.stderr,re.I);time.sleep(min(90,max(int(m[1]) if m else 5,5+n*3))+1)
    raise SystemExit('Vikipedi yanıt vermedi')
AYL='january february march april may june july august september october november december'.split();ay=lambda s:next((i+1 for i,a in enumerate(AYL) if a[:3]==s.lower()[:3]),0)
def kes(s,a='{{',b='}}'): # iç içe şablonları içten dışa çözer
    def f(m):
        p=[x.strip() for x in m[1].split('|')];t=p[0].lower();v=[re.sub(r'^\d=','',x) for x in p[1:] if not re.match(r'^[a-z_]+\s*=',x)]
        if t in('dts','start date','date','dts2','vgrelease date'):
            if len(v)==1:return v[0]
            y=next((x for x in v if re.fullmatch(r'\d{4}',x)),'');r=[x for x in v if x!=y];mm=r[0] if r else '';mm=mm if not mm.isdigit() else AYL[int(mm)-1] if 0<int(mm)<13 else '';return f"{mm} {r[1] if len(r)>1 else ''} {y}"
        if t in('tba','dtba','unreleased','n/a','na','cancelled','tbd'):return'TBA' if t in('tba','dtba','tbd') else 'YOK'
        if t=='sort':return v[1] if len(v)>1 else v[0] if v else ''
        if t in('va','nowrap','small','not a typo','sic','lang','abbr','visible anchor','nihongo','ill','interlanguage link','nobold','center','anchor'):return'' if t=='anchor' else (v[1] if t=='lang' and len(v)>1 else v[0] if v else '')
        if t in('hlist','ubl','unbulleted list','flatlist','plainlist','plain list','csv','cslist'):return', '.join(v)
        if t in('vgrelease','video game release','vgrh','vrgelease'):return', '.join(v[1::2])
        if t=='!':return'|'
        return''
    for _ in range(12):
        y=re.sub(r'\{\{([^{}]*)\}\}',f,s)
        if y==s:break
        s=y
    return s
def duz(s):
    s=re.sub(r'\[\[(?:[^\[\]|]*\|)?([^\[\]|]*)\]\]',r'\1',s);s=re.sub(r'\[\[(?:[^|]*\|)?|\]\]','',s);s=re.sub(r'<br ?/?>|\n\s*\*?',', ',s);s=re.sub(r'<[^>]*>','',s);s=html.unescape(s);s=re.sub(r"'{2,}",'',s)
    return re.sub(r'\s+',' ',re.sub(r'(,\s*)+',', ',s)).strip(' ,')
def tarih(s,yil=''): # yil: sayfanın yılı; tarihte yıl yazmıyorsa o kullanılır
    s=duz(s)
    if not s or re.search(r'\bYOK\b|cancel|unrelease',s,re.I):return''
    if yil and not re.search(r'\b20[0-3]\d\b',s) and re.search(r'\bQ[1-4]\b|\b('+'|'.join(a[:3] for a in AYL)+')',s,re.I):s+=' '+yil
    y=re.search(r'\b(20[012]\d|203\d)\b',s)
    if not y:return'?' if re.search(r'TB[AD]|announced',s) else ''
    y=y[1];m=re.search(r'\b('+'|'.join(a[:3] for a in AYL)+r')[a-z]*\.?\s+(\d{1,2})?\b',s,re.I)or re.search(r'\b(\d{1,2})\s+('+'|'.join(a[:3] for a in AYL)+')',s,re.I)
    if m:
        a,b=m[1],m[2]
        if a.isdigit():a,b=b,a
        if b and 0<int(b)<32:
            try:return datetime.date(int(y),ay(a),int(b)).isoformat()
            except ValueError:pass
        return f'{y}-{ay(a):02}'
    q=re.search(r'\bQ([1-4])\b',s);return f'{y}-Q{q[1]}' if q else y
def tablolar(s):
    s=re.sub(r'<!--.*?-->','',s,flags=re.S);s=re.sub(r'<ref[^>/]*/>','',s);s=re.sub(r'<ref[^>]*>.*?</ref>','',s,flags=re.S);s=re.sub(r'\[\[(?:File|Image):[^\]]*\]\]','',s)
    for t in re.findall(r'^\s*:*\{\|.*?^\s*\|\}',s,flags=re.S|re.M):
        # bağlantı ve şablonların içindeki | hücre ayırıcı sayılmasın
        t=re.sub(r'\[\[[^\[\]]*\]\]',lambda m:m[0].replace('|','\x01'),t)
        t=kes(re.sub(r'\{\{([^{}]*)\}\}',lambda m:m[0],t)).replace('\x02','')
        R=[];acik={}
        for b in re.split(r'^\s*\|-.*$',t,flags=re.M)[0:]:
            h=[]
            for l in b.split('\n'):
                l=l.strip()
                if l.startswith(('{|','|}','|+')):continue
                if l[:1] in'|!' and l:
                    for i,c in enumerate(re.split(r'\|\||!!' if l[0]=='!' else r'\|\|',l[1:])):
                        p=re.match(r'([^|\[\]]*?)\|(?!\|)(.*)',c,re.S);o=p[1] if p and('=' in p[1]) else '';h.append([l[0],o,(p[2] if o else c)])
                elif h:h[-1][2]+='\n'+l
            if not h:continue
            r=[];k=0;it=iter(h)
            while True:
                if k in acik and acik[k][0]>0:acik[k][0]-=1;r.append(acik[k][1]);k+=1;continue
                x=next(it,None)
                if x is None:break
                v=[x[0],x[2].strip().replace('\x01','|')];m=re.search(r'rowspan\s*=\s*"?(\d+)',x[1]);c=re.search(r'colspan\s*=\s*"?(\d+)',x[1])
                for _ in range(int(c[1]) if c else 1):
                    if m and int(m[1])>1:acik[k]=[int(m[1])-1,v]
                    r.append(v);k+=1
            R.append(r)
        yield R
HARF={'playstation 5':'b','ps5':'b','playstation 4':'e','ps4':'e','nintendo switch 2':'d','ns2':'d','switch 2':'d','nintendo switch':'g','ns':'g','switch':'g','windows':'a','win':'a','microsoft windows':'a','xbox series x/s':'c','xbox series x and series s':'c','xsxs':'c','xbsx':'c','xsx/s':'c','xbx/s':'c','xsx':'c','xbsx/s':'c','xbox one':'f','xone':'f','xbo':'f','ios':'F','android':'E','droid':'E'}
def oku(t,s):
    plat='d' if 'Switch 2' in t else 'g' if 'Switch' in t else 'b' if 'PlayStation 5' in t or 'VR2' in t else 'e' if 'PlayStation 4' in t else '';O=[];yil=(re.search(r'released in (\d{4})',t)or[0,''])[1]
    for R in tablolar(s):
        i=next((n for n,r in enumerate(R[:3]) if any(re.match(r'title',duz(c[1]),re.I) for c in r) and sum(c[0]=='!' for c in r)>2),None)
        if i is None:continue
        b=[duz(c[1]).lower() for c in R[i]];say=lambda *k:[n for n,x in enumerate(b) if x.startswith(k)]
        T,G,D,Y,C,P=say('title'),say('genre'),say('developer'),say('publisher'),say('release','date','approximate'),say('platform')
        TP=say('type')
        if not T or not(C or P) or say('shutdown') or say('average','network','event','distributor','month'):continue
        for r in R[i+1:]:
            if len(r)<=T[0] or len(r)<4 or all(c[0]=='!' for c in r):continue
            al=lambda k:duz(r[k[0]][1]) if k and k[0]<len(r) else ''
            h=r[T[0]][1];n=al(T)
            if not n or len(n)>140:continue
            tip=al(TP).lower()
            if re.search(r'expansion|dlc|episode|season|update|downloadable|content|demo|chapter',tip):continue
            m=re.search(r'\[\[([^\[\]|#]+)',h);td=[x for x in(tarih(r[c][1],yil) for c in C if c<len(r)) if x]
            if plat:p={plat:min(td,key=lambda x:(x=='?',len(x)<10,x)) if td else ''}
            else:p={HARF[x]:td[0] if td else '?' for x in re.split(r'\s*,\s*',al(P).lower()) if x in HARF}
            if not set(p)&set('bdeg'):continue
            O.append([n,al(D),al(Y),al(G),p,m[1].strip() if m else ''])
    return O
if __name__=='__main__':
    # Az istek: önce dizin ve yıl sayfaları, sonra dizinlerin gösterdiği alt sayfalar
    Y=datetime.date.today().year;L=['List of Nintendo Switch 2 games','List of Nintendo Switch games','List of PlayStation 5 games','List of PlayStation 4 games','List of PlayStation 4 free-to-play games','List of PlayStation VR2 games','List of video games in development']+[f'List of video games released in {y}' for y in range(2021,Y+3)];S={}
    def al(l):
        c={}
        while 1:
            d=api(action='query',prop='revisions',rvprop='content',rvslots='main',redirects='1',titles='|'.join(l),**c)
            for p in d['query']['pages']:
                if 'revisions' in p:S[p['title']]=p['revisions'][0]['slots']['main']['content']
            if 'continue' not in d:return
            c=d['continue'];time.sleep(3)
    al(L);alt=sorted({t.replace('&ndash;','–').strip() for k in S for t in re.findall(r'(List of (?:Nintendo Switch(?: 2)?|PlayStation [45]) games \([^)|\]#]*\))',S[k])}-set(S))
    time.sleep(3)
    if alt:al(alt)
    if len(sys.argv)>2:json.dump(S,open(sys.argv[2],'w'))
    O=[]
    for t in sorted(S):o=oku(t,S[t]);print(t,len(o),flush=True);O+=o
    if len(O)<9000:raise SystemExit(f'liste eksik geldi: {len(O)}')
    json.dump(O,open(sys.argv[1],'w'),ensure_ascii=False);print('toplam',len(O))
