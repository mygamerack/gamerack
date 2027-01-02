# Forumdaki herkese açık konuları arama motorlarının ve bağlantı önizlemelerinin okuyabileceği düz sayfalara çevirir.
# Kullanım: python3 -I konu_yaz.py DEPO YAYIN_ADRESI COMMIT   (Supabase adresi ve herkese açık anahtar DEPO/ayar.js'den okunur)
# DEPO içine konu/<no>/index.html, konu/index.html, konu/konu.css, konu/hepsi.json, konu/durum.txt ve sitemap.xml yazar. Bu dosyalar depoya kaydedilmez:
# silinen bir yazı git geçmişinde kalmasın diye yalnız yayına giderler. Son satırda yayımlamak gerekiyorsa degisti=1 yazar.
import sys,os,re,json,html,time,gzip,hashlib,shutil,urllib.request,urllib.error
D,YAYIN,SHA=sys.argv[1].rstrip('/')+'/',sys.argv[2].rstrip('/'),sys.argv[3]
SITE='https://gamerack.org';SURUM='1';e=html.escape
A=open(D+'ayar.js').read();URL=re.search(r'https://[a-z0-9]+\.supabase\.co|http://localhost:\d+',A)[0];KEY=re.search(r'sb_publishable_[\w-]+',A)[0]
BOL={'genel':'Genel sohbet','oyun':'Oyunlar','oneri':'Ne oynasam?','haber':'Haberler ve çıkışlar','yardim':'Yardım','site':'Gamerack'}
ETK={'soru':'Soru','tartisma':'Tartışma','rehber':'Rehber','inceleme':'İnceleme','duyuru':'Duyuru'}
AY='Ocak Şubat Mart Nisan Mayıs Haziran Temmuz Ağustos Eylül Ekim Kasım Aralık'.split()
def al(u,veri=None,dene=4):
    for i in range(dene):
        try:
            r=urllib.request.Request(u,veri and json.dumps(veri).encode(),{'accept-encoding':'gzip','user-agent':'gamerack-yayin','cache-control':'no-cache',**({'apikey':KEY,'content-type':'application/json'} if veri is not None else {})},method='POST' if veri is not None else 'GET')
            if veri=={}:r.data=b'{}'
            with urllib.request.urlopen(r,timeout=30) as c:b=c.read();return gzip.decompress(b) if c.headers.get('content-encoding')=='gzip' else b
        except urllib.error.HTTPError as x:
            if x.code in(400,401,403,404):raise
            son=x
        except OSError as x:son=x
        if i<dene-1:time.sleep(3*(i+1))
    raise son
rpc=lambda ad,v:json.loads(al(f'{URL}/rest/v1/rpc/{ad}',v))
# ---- yazı biçimi (site içindeki zgH ile aynı kurallar)
OYB=re.compile(r'\[oyun:([a-z0-9-]{1,64})\|([^\]\n|]{1,160})\]');YTB=re.compile(r'^\s*https://(?:www\.|m\.)?(?:youtube\.com/(?:watch\?(?:[^\s#]*&)?v=|shorts/|live/)|youtu\.be/)([\w-]{11})(?![\w-])\S*\s*$',re.A)
SPO=re.compile(r'\|\|([\s\S]+?)\|\|')
def bicim(t):
    K=[]
    def k(h):K.append(h);return f'\x01{len(K)-1}\x01'
    bag=lambda u,y:f'<a href="{e(u)}" rel="nofollow ugc noopener">{y}</a>'
    def duz(m):
        u=m[0];s=re.search(r'[.,;:!?)*~]+$',u);s=s[0] if s else '';a=u[:len(u)-len(s)] if s else u;return k(bag(a,e(a)))+s
    def adli(m):
        h=re.match(r'https://([^/?#:]+)',m[2]);h=h[1] if h else ''
        return k(bag(m[2],e(m[1]))+('' if m[1]==h or (m[1]+'/').startswith(f'https://{h}/') else f' <small>({e(h)})</small>'))
    def ic(s):
        s=OYB.sub(lambda m:k(f'<a href="/#oyun/{m[1]}">{e(m[2])}</a>'),s)
        s=re.sub(r'\[([^\]\n\x01]{1,200})\]\((https://[^\s<>"\')\x01]+)\)',adli,s);s=re.sub(r'https://[^\s<>"\'|\x01]+',duz,s);s=e(s)
        s=re.sub(r'\*\*(\S(?:[^\n]*?\S)?)\*\*',r'<b>\1</b>',s);s=re.sub(r'~~(\S(?:[^\n]*?\S)?)~~',r'<s>\1</s>',s)
        return re.sub(r'(?m)(^|[\s(>])\*([^\s*](?:[^*\n]*?[^\s*])?)\*(?=$|[\s.,;:!?)<])',r'\1<em>\2</em>',s)
    def blk(s):
        o=[];d=[];l=s.split('\n');i=0
        def bos():
            y='\n'.join(d).strip('\n');d.clear()
            if y:o.append(f'<p>{ic(y)}</p>')
        while i<len(l):
            r=next((r for a,r in((r'> ?',r'^> ?'),(r'[-•] +\S',r'^[-•] +'),(r'\d{1,3}[.)] +\S',r'^\d{1,3}[.)] +')) if re.match(a,l[i])),None)
            if not r:
                v=YTB.match(l[i]);h=re.match(r'^#{2,3} +(\S.*)$',l[i])
                if v or h:bos();o.append(f'<p>{bag("https://www.youtube.com/watch?v="+v[1],"YouTube videosu")}</p>' if v else f'<h3>{ic(h[1])}</h3>')
                else:d.append(l[i])
                i+=1;continue
            bos();b=[];n=re.match(r'\d+',l[i])
            while i<len(l) and re.match(r,l[i]):b.append(re.sub(r,'',l[i],count=1));i+=1
            o.append(f'<blockquote>{blk(chr(10).join(b))}</blockquote>' if r[1]=='>' else (f'<ol start="{int(n[0])}">' if n else '<ul>')+''.join(f'<li>{ic(x)}</li>' for x in b)+('</ol>' if n else '</ul>'))
        bos();return ''.join(o)
    s=re.sub(r'[\x00\x01]','',t or '').replace('\r','')
    s=re.sub(r'```\n?([\s\S]+?)\n?```',lambda m:k(f'<code class="kd">{e(m[1])}</code>'),s);s=re.sub(r'`([^`\n]+)`',lambda m:k(f'<code>{e(m[1])}</code>'),s)
    s=SPO.sub(lambda m:k(f'<span data-nosnippet class="sp" tabindex="0" title="Spoiler, görmek için dokun"><span>{ic(m[1])}</span></span>') if m[1].strip() else m[0],s)
    h=blk(s)
    for _ in range(6):
        if '\x01' not in h:break
        h=re.sub(r'\x01(\d+)\x01',lambda m:K[int(m[1])],h)
    return h
def duzY(t,n=0):
    s=SPO.sub('[spoiler]',t or '');s=OYB.sub(r'\2',s);s=re.sub(r'```|\*\*|~~|`','',s);s=re.sub(r'(?m)^(> ?|[-•] +|#{2,3} +)','',s);s=re.sub(r'\[([^\]\n]+)\]\(https://[^\s)]+\)',r'\1',s);s=' '.join(s.split())
    return s if not n or len(s)<=n else s[:n].rsplit(' ',1)[0]+'…'
gun=lambda t:f'{int(t[8:10])} {AY[int(t[5:7])-1]} {t[:4]}'
CSS='''@font-face{font-family:Gabarito;font-weight:400 900;font-display:swap;src:url(/yazi/gabarito-latin-ext.woff2) format("woff2");unicode-range:U+0100-02BA,U+1E00-1EFF,U+20A0-20C0}@font-face{font-family:Gabarito;font-weight:400 900;font-display:swap;src:url(/yazi/gabarito-latin.woff2) format("woff2");unicode-range:U+0000-00FF,U+0131,U+0152-0153,U+2000-206F}@font-face{font-family:Onest;font-weight:100 900;font-display:swap;src:url(/yazi/onest-latin-ext.woff2) format("woff2");unicode-range:U+0100-02BA,U+1E00-1EFF,U+20A0-20C0}@font-face{font-family:Onest;font-weight:100 900;font-display:swap;src:url(/yazi/onest-latin.woff2) format("woff2");unicode-range:U+0000-00FF,U+0131,U+0152-0153,U+2000-206F}
*{box-sizing:border-box}html{color-scheme:dark;background:#170d0e}body{margin:0 auto;max-width:880px;padding:20px 20px 64px;font:17px/1.6 Onest,system-ui,sans-serif;color:#f7f4ef;overflow-wrap:anywhere}a{color:inherit;text-underline-offset:4px;text-decoration-color:#ffffff66}header{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}header>a:first-child{display:inline-flex;align-items:center;gap:12px;min-height:48px;font:800 24px/1 Gabarito,system-ui,sans-serif;text-decoration:none}header img{width:44px;height:44px;border-radius:12px}.b{display:inline-flex;align-items:center;min-height:48px;padding:0 22px;border-radius:99px;background:#ffffff1c;font-weight:700;text-decoration:none}.b.ana{background:#e5695b;color:#121114}h1{margin:28px 0 8px;font:800 clamp(32px,6vw,52px)/1.08 Gabarito,system-ui,sans-serif;text-wrap:balance}h2{margin:36px 0 12px;font:800 26px/1.2 Gabarito,system-ui,sans-serif}h3{margin:20px 0 4px;font:700 21px/1.3 Gabarito,system-ui,sans-serif}.m{margin:0 0 20px;color:#cdbfbb;font-size:15px}article{margin:14px 0;padding:18px 20px;border-radius:22px;background:#ffffff12;box-shadow:inset 0 0 0 1.5px #ffffff1f;scroll-margin-top:16px}article:target{box-shadow:inset 0 0 0 2px #e5695b}article p,article ul,article ol,article blockquote{margin:8px 0}article p{white-space:pre-line}.y{display:flex;flex-wrap:wrap;gap:2px 12px;align-items:baseline;margin:0 0 6px!important;color:#cdbfbb;font-size:15px}.y a,.y b{color:#f7f4ef;font-weight:700}.c{margin-left:auto;color:#7fe0a0}blockquote{padding:4px 0 4px 16px;border-left:3px solid #ffffff3d;color:#dfd5d1}code{padding:2px 6px;border-radius:8px;background:#0006;font-size:15px}.kd{display:block;padding:12px 14px;white-space:pre-wrap}.sp{border-radius:8px;background:#ffffff2e;cursor:pointer}.sp>*{opacity:0}.sp:focus>*,.sp:hover>*{opacity:1}.l{display:block;text-decoration:none}.l b{display:block;font-size:19px}.l span{color:#cdbfbb;font-size:15px}footer{margin-top:44px;color:#cdbfbb;font-size:15px}footer a{display:inline-flex;align-items:center;min-height:44px;margin-right:18px}.iz a{display:inline-flex;align-items:center;min-height:44px}dl{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:10px;margin:22px 0}dl div{padding:14px 18px;border-radius:18px;background:#ffffff12}dt{color:#cdbfbb;font-size:15px}dd{margin:0;font-weight:700}.gl{display:grid;grid-template-columns:repeat(auto-fill,minmax(250px,1fr));gap:8px;margin:14px 0;padding:0;list-style:none}.gl li{display:flex;flex-direction:column;justify-content:center;min-height:64px;padding:8px 16px;border-radius:18px;background:#ffffff12}.gl a{display:flex;align-items:center;min-height:44px;font-weight:700;line-height:1.3;text-decoration:none}.gl small{color:#cdbfbb;font-size:14px;line-height:1.35}.yn{display:flex;flex-wrap:wrap;gap:8px}
html{background:#121114}body{min-height:100svh}body::before{content:"";position:fixed;z-index:-1;inset:0;background:radial-gradient(900px 600px at 88% -10%,#e5695b3d,#0000 70%),radial-gradient(760px 640px at -10% 45%,#2f6b6447,#0000 70%)}
.b{background:linear-gradient(#ffffff38,#ffffff14 40%,#ffffff24);box-shadow:inset 0 0 0 1.5px #ffffff30,inset 0 2px 1px #ffffff9c,inset 0 -1px 1px #ffffff52;transition:transform .5s cubic-bezier(.2,1.3,.4,1)}.b.ana{background:linear-gradient(#ffffff73,#fff0 60%),#e5695b;box-shadow:inset 0 2px 1px #ffffffb8,inset 0 -1px 1px #ffffff59,0 8px 20px #0004}.b:active{transform:scale(.94)}
article,dl div,.gl li{background:linear-gradient(#ffffff21,#ffffff0d 42%,#ffffff17);box-shadow:inset 0 0 0 1.5px #ffffff26,inset 0 1.5px 1px #ffffff73,inset 0 -1px 1px #ffffff2e,0 10px 26px #0003}article{border-radius:28px}dl div,.gl li{border-radius:22px}.gl li{position:relative;transition:transform .5s cubic-bezier(.2,1.3,.4,1)}.gl li:has(a:only-of-type) a::after{content:"";position:absolute;inset:0;border-radius:22px}
@media(hover:hover){.b:not(.ana):hover{background:linear-gradient(#ffffff5c,#ffffff2e 40%,#ffffff40)}.b:hover{transform:scale(1.04)}.gl li:hover{transform:translateY(-3px);background:linear-gradient(#ffffff38,#ffffff1c 42%,#ffffff29)}}
@media(prefers-reduced-motion:no-preference){@keyframes ac{from{opacity:0;transform:translateY(26px) scale(.95)}}h1,article,dl div,.gl li,body>p{animation:ac .6s cubic-bezier(.2,1.2,.4,1) backwards}:is(dl div,.gl li,article):nth-child(2){animation-delay:.05s}:is(dl div,.gl li,article):nth-child(3){animation-delay:.1s}:is(dl div,.gl li,article):nth-child(4){animation-delay:.15s}:is(dl div,.gl li,article):nth-child(n+5){animation-delay:.2s}}
@media(prefers-reduced-motion:reduce){.b,.gl li{transition:none}}
'''
def sayfa(yol,baslik,tanim,govde,ek='',tur='website',dugme=''):
    u=SITE+yol
    return f'''<!DOCTYPE html>
<html lang="tr"><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'self'; font-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="referrer" content="strict-origin-when-cross-origin">
<title>{e(baslik)} | Gamerack</title><meta name="description" content="{e(tanim)}"><link rel="canonical" href="{u}">
<meta property="og:type" content="{tur}"><meta property="og:site_name" content="Gamerack"><meta property="og:locale" content="tr_TR"><meta property="og:title" content="{e(baslik)}"><meta property="og:description" content="{e(tanim)}"><meta property="og:url" content="{u}"><meta property="og:image" content="{SITE}/logo/simge-512.png"><meta property="og:image:width" content="512"><meta property="og:image:height" content="512"><meta property="og:image:alt" content="Gamerack"><meta name="twitter:card" content="summary"><meta name="theme-color" content="#e5695b">
<link rel="icon" href="/logo/simge.svg" type="image/svg+xml"><link rel="stylesheet" href="/konu/konu.css">{ek}</head><body>
<header><a href="/"><img src="/logo/simge.svg" alt="" width="44" height="44">Gamerack</a>{dugme}</header>
<main>{govde}</main><footer><a href="/oyun/">Oyunlar</a><a href="/oyun/takvim/">Çıkış takvimi</a><a href="/konu/">Forum konuları</a><a href="/yasal.html">Kurallar ve gizlilik</a></footer></body></html>
'''
def yazar(x,i,c=0):return f'<p class="y"><a href="/#uye/{e(x["ad"])}" rel="nofollow">{e(x["ad"])}</a><time datetime="{e(x["t"])}">{gun(x["t"])}</time>{"<span>düzenlendi</span>" if x.get("duzenli") else ""}{"<span class=c>Çözüm</span>" if c else ""}</p>'
def konu_html(d):
    k=d['konu'];i=k['id'];u=f'{SITE}/konu/{i}/';cz=(k.get('cozum') or {}).get('id');ad=lambda a:{'@type':'Person','name':a,'url':f'{SITE}/#uye/{a}'}
    L={'@context':'https://schema.org','@type':'DiscussionForumPosting','mainEntityOfPage':u,'url':u,'headline':k['baslik'][:110],'text':duzY(k['metin'],5000) or k['baslik'],'datePublished':k['t'],**({'dateModified':k['duzenli']} if k.get('duzenli') else {}),'author':ad(k['ad']),
       'interactionStatistic':[{'@type':'InteractionCounter','interactionType':'https://schema.org/CommentAction','userInteractionCount':k['yanit']},{'@type':'InteractionCounter','interactionType':'https://schema.org/LikeAction','userInteractionCount':(k.get('tepki') or {}).get('n',0)}],
       'comment':[{'@type':'Comment','url':f'{u}#y{y["id"]}','text':duzY(y['metin'],2000) or '…','datePublished':y['t'],'author':ad(y['ad'])} for y in d['yanit'][:50]]}
    et=ETK.get(k.get('etiket'));ust=' · '.join(filter(None,[BOL.get(k['bolum'],''),et,k.get('oyun_ad') and e(k['oyun_ad']),f'{k["yanit"]} yanıt']))
    o=f'<h1>{e(k["baslik"])}</h1><p class="m">{ust}</p><article id="y{i}">{yazar(k,i)}{bicim(k["metin"])}'
    if k.get('puan'):o+=f'<h3>Puan: {int(k["puan"])}/10</h3>'
    for a,b in(('Artıları','arti'),('Eksileri','eksi')):
        if k.get(b):o+=f'<h3>{a}</h3><ul>'+''.join(f'<li>{e(x)}</li>' for x in k[b])+'</ul>'
    if k.get('secenek'):o+='<h3>Anket</h3><ul>'+''.join(f'<li>{e(x)}</li>' for x in k['secenek'])+'</ul>'
    o+='</article>'+(f'<h2>{k["yanit"]} yanıt</h2>' if d['yanit'] else '')
    for y in d['yanit']:
        a=f'<blockquote><b>{e(y["alinti_ad"])}</b><p>{e(duzY(y["alinti_metin"],280))}</p></blockquote>' if y.get('alinti_ad') and y.get('alinti_metin') and y.get('alinti')!=i else ''
        o+=f'<article id="y{y["id"]}">{yazar(y,i,y["id"]==cz)}{a}{bicim(y["metin"])}</article>'
    if k['yanit']>len(d['yanit']):o+=f'<p><a href="/#konu/{i}">Öbür yanıtları forumda oku</a></p>'
    js=json.dumps(L,ensure_ascii=False,separators=(',',':')).replace('<','\\u003c').replace('\u2028','\\u2028').replace('\u2029','\\u2029')
    return sayfa(f'/konu/{i}/',k['baslik'],duzY(k['metin'],200) or f'{k["ad"]} tarafından açılan konu',o+f'<p><a class="b ana" href="/#konu/{i}">Foruma git ve yanıtla</a></p>',f'<script type="application/ld+json">{js}</script>','article',f'<a class="b ana" href="/#konu/{i}">Foruma git</a>')
def oku(i):
    d=rpc('konu_oku',{'hangi':i})
    if not d:return None
    while len(d['yanit'])<min(d['konu']['yanit'],200):
        y=(rpc('konu_oku',{'hangi':i,'atla':len(d['yanit'])}) or {}).get('yanit')
        if not y:break
        d['yanit']+=y
    sec=lambda x,a:{b:x.get(b) for b in a if x.get(b) is not None}
    K='id ad t duzenli metin baslik bolum etiket oyun_ad puan arti eksi secenek yanit'.split();Y='id ad t duzenli metin alinti alinti_ad alinti_metin'.split()
    k=sec(d['konu'],K);k['tepki']={'n':(d['konu'].get('tepki') or {}).get('n',0)};c=d['konu'].get('cozum')
    if c:k['cozum']={'id':c['id']}
    return {'konu':k,'yanit':[sec(y,Y) for y in d['yanit']]}
def ana():
    try:eski=json.loads(al(YAYIN+f'/konu/hepsi.json?{int(time.time())}',dene=2))
    except Exception:eski={}
    try:durum=al(YAYIN+f'/konu/durum.txt?{int(time.time())}',dene=2).decode().strip()
    except Exception:durum=''
    # haftalık sohbet ve çıkan oyunların konusu: zamanı geldiyse veritabanı kendisi açar (forum4.sql), değilse hiçbir şey olmaz
    try:print('kendiliğinden açılan konu:',rpc('forum_otomatik',{}))
    except Exception as x:print('forum_otomatik çalışmadı:',type(x).__name__)
    try:
        H=rpc('forum_harita',{});yeni={}
        for h in H:
            i=str(h['id']);x=eski.get(i)
            if x and x['iz']==h['iz'] and x.get('s')==SURUM:yeni[i]={**x,'t':h['t']};continue
            v=oku(h['id'])
            if v:yeni[i]={'iz':h['iz'],'s':SURUM,'t':h['t'],'v':v}
    except urllib.error.HTTPError as x:
        if x.code==404:print('forum3.sql henüz kurulmamış, konu sayfası yazılmadı');yeni={}
        else:raise
    except OSError as x:
        print('Veritabanına ulaşılamadı, yayındaki konu sayfaları korunuyor:',type(x).__name__);yeni=eski
    iz=hashlib.md5(json.dumps([SURUM,[(i,yeni[i]['iz']) for i in sorted(yeni,key=int)]]).encode()).hexdigest()
    shutil.rmtree(D+'konu',ignore_errors=True);os.makedirs(D+'konu')
    L=sorted(yeni.values(),key=lambda x:x['t'],reverse=True)
    for x in L:
        y=f'{D}konu/{int(x["v"]["konu"]["id"])}';os.makedirs(y);open(y+'/index.html','w').write(konu_html(x['v']))
    g='<h1>Forum konuları</h1><p class="m">Gamerack forumunda konuşulanlar. Yazmak için foruma git.</p>'+''.join(f'<article><a class="l" href="/konu/{x["v"]["konu"]["id"]}/"><b>{e(x["v"]["konu"]["baslik"])}</b><span>{BOL.get(x["v"]["konu"]["bolum"],"")} · {e(x["v"]["konu"]["ad"])} · {x["v"]["konu"]["yanit"]} yanıt · {gun(x["t"])}</span></a></article>' for x in L)
    open(D+'konu/index.html','w').write(sayfa('/konu/','Forum konuları','Gamerack forumunda oyunlar üzerine açılan konular: sorular, rehberler, incelemeler ve sohbet.',g,dugme='<a class="b ana" href="/#forum">Foruma git</a>'))
    open(D+'konu/konu.css','w').write(CSS);json.dump(yeni,open(D+'konu/hepsi.json','w'),ensure_ascii=False,separators=(',',':'));open(D+'konu/durum.txt','w').write(f'{SHA} {iz}\n')
    s=[(SITE+'/',None),(SITE+'/en.html',None),(SITE+'/konu/',L and L[0]['t']),(SITE+'/yasal.html',None),(SITE+'/legal.html',None)]+[(f'{SITE}/konu/{x["v"]["konu"]["id"]}/',x['t']) for x in L]
    open(D+'sitemap.xml','w').write('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'+''.join(f'<url><loc>{u}</loc>{f"<lastmod>{t[:10]}</lastmod>" if t else ""}</url>\n' for u,t in s)+'</urlset>\n')
    print(len(yeni),'konu');print('degisti='+str(int(durum!=f'{SHA} {iz}')))
if __name__=='__main__':ana()
