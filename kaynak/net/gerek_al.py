# Sistem gereksinimleri: Steam mağaza sayfasının bilgisinden (anahtar istemez) yalnız işlemci, ekran kartı, bellek ve alan satırları.
# Steam beş dakikada en çok 200 oyun sorulmasına izin verir; bu yüzden her çalışmada en bilinen oyunlardan eksik ya da en eski olan birkaç yüzü alınır.
# net/gerek.json: {"1245620":["20270102",[işlemci,ekran kartı,bellek,alan],[önerilenler]]}. Gereksinimi yazmayan oyunda yalnız gün durur.
import json,re,html,sys,os,time,urllib.request,urllib.error,datetime
K=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/';O=K+('../' if os.path.exists(K+'../hepsi') else '../oyun-sitesi/');Y=K+'net/gerek.json'
EN=6000 # kaç oyun izlenir
ALAN=[r'processor|cpu',r'graphics|video(?: card)?|gpu',r'memory|ram',r'storage|hard (?:disk|drive)(?: space)?|disk space|hdd']
def satir(h):
    if not h:return None
    L=[re.sub(r'\s+',' ',html.unescape(re.sub('<[^>]+>',' ',x))).strip(' :') for x in re.split(r'<br\s*/?>|</?li>|</?ul[^>]*>|</?p>|\n',h)];r=[]
    for a in ALAN:
        v=next((m[1].strip() for x in L if (m:=re.match(rf'(?:{a})\s*\*?\s*:\s*(.+)$',x,re.I))),'');r.append(re.sub('[™®©]|\\((?:TM|R)\\)','',v,flags=re.I).strip()[:160])
    return r if any(r) else None
def al(i):
    u=f'https://store.steampowered.com/api/appdetails?appids={i}&l=english&cc=us&filters=basic'
    d=json.load(urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'game-archive/1.0'}),timeout=25))
    d=(d or{}).get(str(i));
    if d is None:raise ValueError('boş')
    q=(d.get('data') or {}) if d.get('success') else {};q=q.get('pc_requirements') if isinstance(q,dict) else {}
    return [satir(q.get('minimum')),satir(q.get('recommended'))] if isinstance(q,dict) else [None,None]
def sira():
    l=[x.split('|')[0] for x in json.load(open(O+'hepsi/0.json'))];a=[i for i in l if i.isdigit()][:EN]
    b=[g['id'][1:] for g in json.load(open(O+'games.json')) if re.fullmatch(r's\d+',g['id'])][:1500]
    r=[]
    for k in range(max(len(a),len(b))):r+=a[k*4:k*4+4]+b[k:k+1]
    return list(dict.fromkeys(r))
if __name__=='__main__':
    say=int(sys.argv[1]);G=json.load(open(Y)) if os.path.exists(Y) else {};L=sira();bu=datetime.date.today();eski=(bu-datetime.timedelta(60)).strftime('%Y%m%d');bu=bu.strftime('%Y%m%d')
    is_=[i for i in L if i not in G]+sorted([i for i in L if i in G and G[i][0]<eski],key=lambda i:G[i][0]);n=h=0
    for i in is_[:say]:
        try:r=al(i)
        except urllib.error.HTTPError as e:
            if e.code not in(429,403):h+=1;continue
            print('Steam dur dedi',n,flush=True)
            if len(sys.argv)<3:break
            time.sleep(70);continue
        except Exception:h+=1;time.sleep(3);continue
        G[i]=[bu]+[x for x in r if x] if r[0] or not r[1] else [bu,['']*4,r[1]];n+=1
        if n%100==0:json.dump(G,open(Y,'w'),ensure_ascii=False,separators=(',',':'))
        time.sleep(1.55)
    json.dump(G,open(Y,'w'),ensure_ascii=False,indent=None,separators=(',',':'));print('Gereksinim',len(G),'yeni',n,'hata',h,'kalan',len([i for i in L if i not in G]))
