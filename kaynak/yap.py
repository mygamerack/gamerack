import sys;sys.path.insert(0,'/home/user/oyun-kaynak')
# Kaynaklardan tek index.html üretir: python3 -I yap.py
import json,re,os
os.chdir('/home/user/oyun-kaynak')
eski=open('/tmp/claude-0/s/812457966443/scratchpad/yedek-site/index.html').read()
k=eski.index('<script>');J=eski[k+8:eski.rindex('</script>')].split('\n')
def bul(p,n=0):
    i=[x for x,l in enumerate(J) if l.startswith(p)]
    assert len(i)==1,(p,i);return J[i[0]:i[0]+n+1]
def ic(p,a,b=None):
    t='\n'.join(bul(p,6));i=t.index(a);j=t.index(b,i) if b else len(t);return t[i:j]
def d(t,*L):
    for a,b in L:
        assert t.count(a)==1,(t.count(a),a);t=t.replace(a,b)
    return t
i0=[x for x,l in enumerate(J) if l.startswith('const arsivCiz')][0]
ars=J[i0:i0+12]
oz={
'tm':'const '+ [l for l in ars if l.startswith(' const tm=')][0][7:],
'kont':'\n'.join(ars[[x for x,l in enumerate(ars) if l.startswith(' const kont=')][0]:][:3]),
'gp':'\n'.join(l for l in ars if l.startswith((' const pc=',' const gp=',' const gt='))),
'tara':[l for l in ars if l.startswith(' const tara=')][0],
'games':d(bul('const games=')[0],('const games=','const tumOyun=')),
}
kp=[x for x,l in enumerate(J) if l.startswith('const kutup=')][0]
oz['kh']=[l for l in J[kp:kp+8] if l.startswith(' const h=hep')][0]
oz['kr']=[l for l in J[kp:kp+8] if l.startswith(' const r=hep')][0]
oz['kform']=d(bul('const kform=')[0],("$('kt').textContent=","$('kd').style.setProperty('--c',b||o?renkG(b||{id,n:o.n,y:o.y,yz:1}):'');$('kso').textContent=o||b?sureYazi(b):'';$('kt').textContent="))
ks='\n'.join(bul("$('kf').onsubmit",2));oz['ksub']=ks
oz['yliste']='\n'.join(bul('const yliste=',4)).replace('<span class="num">','<b class="num">').replace('</span> ${o.p.length}','</b> ${o.p.length}').replace("${x.s}</span>","${x.s}</b>")
dt=[x for x,l in enumerate(J) if l.startswith('const detay=')][0]
son=[l for l in J[dt:dt+14] if l.startswith(' if(!g.own){')][0];sub=[l for l in J[dt:dt+14] if l.startswith(" $('yf').onsubmit")][0]
oz['dson']=son+'\n'+d(sub,("const r=e.submitter?.getBoundingClientRect();if(r)burst(r.left+r.width/2,r.top,22)","Kabuk1.dalga(120)"))+'};'
od=[x for x,l in enumerate(J) if l.startswith("$('od').onclick")][0]
oz['fi']=[l for l in J[od:od+6] if l.startswith(" else if(b.parentElement?.id==='fi')")][0]
oz['sil']=[l for l in J[od:od+6] if l.startswith(" else if('sil'in")][0]
db=[x for x,l in enumerate(J) if l.startswith('(async()=>{try{const[db')][0]
e=[x for x,l in enumerate(J) if l.startswith('}catch{}})();')][0];oz['db']='\n'.join(J[db:e+1])
out=[]
for l in open('site.src.js').read().split('\n'):
    if l.startswith('//@@'):out.append(oz[l[4:]])
    elif l.startswith('//@'):
        m=re.match(r'(.*?)(?:\+(\d))?$',l[3:]);out+=bul(m[1],int(m[2] or 0))
    else:out.append(l)
s='\n'.join(out)
s=d(s,("$('kn').value=g.n;$('ko').innerHTML='';","$('kn').value=g.n;$('kso').textContent=sureYazi(g);$('ko').innerHTML='';"))
s=d(s,('/*DEPO*/',open('depo.js').read()));R=json.load(open('renk.json'));s=d(s,('/*RENK*/',json.dumps(R,separators=(',',':'))))
f=eski[eski.index('<footer'):];dip=re.search(r'<p>(.*?)</p>',f,re.S)[1];dip=dip.replace('Yorumları ve fiyat','Tamamlama süreleri 41 bin oyunda HowLongToBeat oyuncularının ortalamasıdır (açık veri dosyaları, 2025 ve 2026); “yaklaşık” yazanlar benzer oyunlardan tahmindir. Yorumları ve fiyat');assert 'HowLongToBeat' in dip;kay='<a href="https://howlongtobeat.com/">HowLongToBeat: oyun süreleri</a>'+''.join(re.findall(r'<a .*?</a>',f[:f.index('</footer>')]))
css=open('stil.css').read()+open('ek.css').read()
for fn in('sivi.js','kabuk.js','cam.js'):assert '</script' not in open(fn).read()
h=open('kabuk.html').read()
h=h.replace('@IMZA@',open('imza.txt').read()) # imza yalnız eski sayfada; imza.txt depoya konmaz
h=d(h,('/*CSS*/',css),('/*DIPNOT*/',dip),('/*KAYNAK*/',kay),('/*SIVI*/',open('kapak.js').read().replace('/*ODAK*/',open('odak.json').read())+open('sivi.js').read()),('/*KABUK*/',open('cam.js').read()+open('kabuk.js').read()),('/*SITE*/',s))
open('site.js','w').write(s)
os.makedirs('/home/user/oyun-takip',exist_ok=True);open('/home/user/oyun-takip/index.html','w').write(h);print(len(h.encode()))

# ---- Kendi adresindeki üyelikli site: aynı sayfa + uye.* (claude.ai sürümü bunları içermez)
SITE='/home/user/oyun-sitesi/'
i=s.index('(async()=>{try{const[db,user]');j=s.index('}catch{}})();',i)+len('}catch{}})();')
u=s[:i]+open('uye.js').read()+open('topluluk.js').read()+open('kart.js').read()+open('meydan.js').read()+open('forum.js').read()+open('bulmaca.js').read()+open('seri.js').read().replace('/*SERI*/',open('seri.txt').read().strip())+open('ekler.js').read()+open('kulup.js').read()+open('defter.js').read()+open('vitrin.js').read()+open('tablo.js').read()+open('tanit.js').read()+open('yedek.js').read()+open('arkadas.js').read()+open('bilgi.js').read()+open('panel.js').read()+open('duzen.js').read()+open('zil.js').read()+open('indirim.js').read()+open('basari.js').read()+open('ozet.js').read()+open('oner.js').read()+open('liste.js').read()+open('steam.js').read()+open('aktar.js').read()+open('profil.js').read()+open('forum3.js').read()+open('forum4.js').read()+'/*DILJS*/uyBasla(ilkUye);'+s[j:]
u=d(u,('const ilkOyun=OA();',"const ilkOyun=OA(),ilkAdres=location.href,ilkUye=/^#uye\\/(.+)$/.test(location.hash)?decodeURIComponent(location.hash.slice(5)):'';"),
 ("const ydurum=()=>ylive&&yazar!==false?'Yorumun ve fiyat beklentin takma adınla herkese görünür.':'Buradan ortak yorum gönderilemiyor; yazdıkların yalnız bu cihazda durur.';",
  "const ydurum=()=>ylive&&yazar!==false?'Yorumun ve fiyat beklentin kullanıcı adınla herkese görünür.':'Yorumunu herkes görsün istiyorsan giriş yap. Giriş yapmazsan yalnız bu cihazda durur.';"),
 ('<div class="iki"><label>Takma adın<input id="ya"','<div class="iki uyeli"><label hidden>Takma adın<input id="ya"'),
 ("const adresKapa=()=>{if(OA())history.replaceState(null,'','#'+","const adresKapa=()=>{if(OA())history.replaceState(null,'',UG==='kisi'&&Kabuk1.aktif===3?'#uye/'+encodeURIComponent(uyAd):(UG==='yon'||UG==='dst')&&Kabuk1.aktif===3?pnAdr():(UG==='msj'||UG==='sohbet')&&Kabuk1.aktif===3?'#mesajlar'+(SK?'/'+encodeURIComponent(SK.ad):''):'#'+"))
u=d(u,("<b>${esc(String(x.ad||'').slice(0,30)||'Adsız oyuncu')}</b>${x.u?'':' (sen)'}","${(k=>k?`<button type=\"button\" class=\"yok\" data-yk=\"${esc(x.ad)}\">${av(String(x.ad||'?'),'',k)}<b>${esc(x.ad)}</b></button><span data-rz=\"${k}\"></span>`:`<b>${esc(String(x.ad||'').slice(0,30)||'Adsız oyuncu')}</b>`)(x.u||ben)}${x.u?'':' (sen)'}"),
 ("if(b.dataset.sek)sekme(+b.dataset.sek);","if(b.dataset.yk){const a=b.dataset.yk;Kabuk1.kapa();setTimeout(()=>uyeGit(a),420)}else if(b.dataset.sek)sekme(+b.dataset.sek);"))
# Kütüphane durumları: 0-3 eski kayıtlardaki anlamını korur. 4 ve 5 oynanmamış oyundur; saate, puana, türlere ve rozetlere katılmaz
u=d(u,("const KS=['Bitirdim','Oynuyorum','Ara verdim','Bıraktım'],","const KS=['Bitirdim','Oynuyorum','Ara verdim','Bıraktım','Oynayacağım','Henüz başlamadım','Her şeyiyle bitirdim','Yeniden oynuyorum','Ara sıra oynuyorum'],KSG=[4,5,1,8,7,2,0,6,3],oynS=o=>o.st!==4&&o.st!==5,bolum=l=>{const b=[[],[],[]];for(const x of l)b[oynS(x[1])?[1,7,8].includes(x[1].st)?1:2:0].push(x);return b},"),
 ("const agirlik=o=>{const p=","const agirlik=o=>{if(!oynS(o))return .3;const p="),
 ("KS.map((s,i)=>`<option value=\"${i}\"${i==(o?.st??0)?' selected':''}>${s}</option>`).join('')","KSG.map(i=>`<option value=\"${i}\"${i==(o?.st??0)?' selected':''}>${KS[i]}</option>`).join('');ksGor()"),
 ("(id?$('kh'):$('kn')).focus()}","(!id?$('kn'):$('kh').closest('label').hidden?$('ks'):$('kh')).focus()}"),
 ("$('kx').onclick=","const ksGor=()=>{const y=!oynS({st:+$('ks').value});for(const e of[$('kh').closest('label'),$('pe'),$('kp'),$('kl').parentElement])e.hidden=y};$('ks').addEventListener('change',ksGor);\n$('kx').onclick="),
 ("${[o.h?tr1(o.h)+' saat':'',KS[o.st]||'',o.p]","${[o.h&&oynS(o)?tr1(o.h)+' saat':'',KS[o.st]||'',o.p]"),
 ("</div>${o.s?`<p class=\"pn\"><b>${+o.s}</b>puan</p>`:''}<div class=\"act\">","</div>${o.s&&oynS(o)?`<p class=\"pn\"><b>${+o.s}</b>puan</p>`:''}<div class=\"act\">"),
 (" const h=hep.reduce((t,[,o])=>t+(+o.h||0),0),p=hep.filter(([,o])=>o.s),ty={};for(const[,o]of hep)"," const oyn=hep.filter(([,o])=>oynS(o)),h=oyn.reduce((t,[,o])=>t+(+o.h||0),0),p=oyn.filter(([,o])=>o.s),ty={};for(const[,o]of oyn)"),
 (".sort(KSIR[sn][1]),on=oneri();",".sort(KSIR[sn][1]),B=bolum(r),on=oneri();"),
 ("<div><b>${say3(hep.length)}</b>oyun</div>","<div><b>${say3(hep.length)}</b>oyun</div>${hep.length>oyn.length?`<div><b>${say3(hep.length-oyn.length)}</b>oynanacak</div>`:''}"),
 ("""<div class="ay" id="oynadik"><div class="bas"><h2>Oynadıklarım</h2><select id="sira" aria-label="Sırala">${op(Object.entries(KSIR).map(([k,[n]])=>[k,n]),sn)}</select></div>${r.length?`<div class="grid">${r.map(kkart).join('')}</div>`:'<p class="bos">Kütüphanende bu ada uyan oyun yok.</p>'}</div>""",
  """${[['Oynayacaklarım','Oynamak istediğin oyunlar burada durur.'],['Şu an oynadıklarım','Oynamaya başladığın oyunlar burada durur.'],['Bitirdiklerim / Oynadıklarım','Bitirdiğin, ara verdiğin ve bıraktığın oyunlar burada durur.']].map(([ba,bo],i)=>`<div class="ay kb" data-kb="${i}"><div class="bas"><h2>${ba}</h2><span class="ks">${say3(B[i].length)} oyun</span>${i?'':`<select id="sira" aria-label="Sırala">${op(Object.entries(KSIR).map(([k,[n]])=>[k,n]),sn)}</select>`}</div>${B[i].length?`<div class="grid">${B[i].map(kkart).join('')}</div>`:`<p class="bos">${q.trim()?'Bu bölümde bu ada uyan oyun yok.':bo}</p>`}</div>`).join('')}"""),
 ("<p class=\"m\">${[o.h?tr1(o.h)+' saat':'',KS[o.st]||'']","<p class=\"m\">${[o.h&&oynS(o)?tr1(o.h)+' saat':'',KS[o.st]||'']"),
 ("Sen: ${[+m.s?m.s+' puan':'puan vermedin',+m.h?tr1(m.h)+' saat':'']","Sen: ${(oynS(m)?[+m.s?m.s+' puan':'puan vermedin',+m.h?tr1(m.h)+' saat':'']:[KS[m.st]])"),
 ("</div>${o.s?`<p class=\"pn\"><b>${o.s}</b>puan</p>`:''}</article>`","</div>${o.s&&oynS(o)?`<p class=\"pn\"><b>${o.s}</b>puan</p>`:''}</article>`"),
 ("sen=u.id===ben,h=l.reduce((t,[,o])=>t+o.h,0),p=l.filter(([,o])=>o.s),ty={};for(const[,o]of l)","sen=u.id===ben,lo=l.filter(([,o])=>oynS(o)),h=lo.reduce((t,[,o])=>t+o.h,0),p=lo.filter(([,o])=>o.s),ty={};for(const[,o]of lo)"),
 ("r=[...l].sort(USR[uyS][1]);","[r2,r3,r]=bolum([...l].sort(USR[uyS][1]));"),
 ("<div><b>${say3(l.length)}</b>oyun</div>","<div><b>${say3(l.length)}</b>oyun</div>${r2.length?`<div><b>${say3(r2.length)}</b>oynanacak</div>`:''}"),
 ("""<div class="ay"><div class="bas"><h2>${sen?'Oyunların':'Oyunları'}</h2><select id="usr" aria-label="Sırala">${Object.entries(USR).map(([k,[n]])=>`<option value="${k}"${k===uyS?' selected':''}>${n}</option>`).join('')}</select></div><div class="grid">${r.slice(0,uyG).map(x=>ukart(x)).join('')}</div>""",
  """${[[sen?'Oynayacakların':'Oynayacakları',r2],[sen?'Şu an oynadıkların':'Şu an oynadıkları',r3],[sen?'Bitirdiklerin / Oynadıkların':'Bitirdikleri / Oynadıkları',r]].filter(x=>x[1].length).map(([ba,x],i)=>`<div class="ay kb"><div class="bas"><h2>${ba}</h2><span class="ks">${say3(x.length)} oyun</span>${i?'':`<select id="usr" aria-label="Sırala">${Object.entries(USR).map(([k,[n]])=>`<option value="${k}"${k===uyS?' selected':''}>${n}</option>`).join('')}</select>`}</div><div class="grid">${x.slice(0,uyG).map(y=>ukart(y)).join('')}</div></div>`).join('')}<div>"""),
 ("${r.length>uyG?`<button class=\"b more\" data-ugoster=\"1\">Daha fazla göster (${say3(r.length-uyG)})</button>`:''}","${(k=>k>0?`<button class=\"b more\" data-ugoster=\"1\">Daha fazla göster (${say3(k)})</button>`:'')([r2,r3,r].reduce((t,x)=>t+Math.max(0,x.length-uyG),0))}"),
 ("kazan(l)","kazan(lo)"))
u=d(u,("$('kt').textContent=kedit?'Kütüphanendeki oyun':'Kütüphaneye ekle';",""),("kciz();if(!$('kd').open)$('kd').showModal();$('kd').scrollTop=0;","kciz();$('knk').hidden=!!b;kGiy(id,b);if(!$('kd').open)$('kd').showModal();$('kd').scrollTop=$('kf').querySelector('.gic').scrollTop=0;ksDur();"),
 ("(!id?$('kn'):$('kh').closest('label').hidden?$('ks'):$('kh')).focus()}","(b?$('kdp').querySelector('[aria-pressed=true]'):$('kn')).focus({preventScroll:true})}"),
 ("$('kn').oninput=()=>{if(!kedit)kid=null;oner()};","$('kn').oninput=()=>{if(!kedit&&kid){kid=null;kGiy()}oner()};"),
 ("$('ko').innerHTML='';kciz();$('kh').focus()}","$('ko').innerHTML='';kciz();kGiy(id,g);$('kd').scrollTop=0}"),
 ("$('hd').showModal();","hesapGiy(yeni);$('hd').showModal();"),
 ("$('hek').hidden=$('hml').hidden=!v;","$('hek').hidden=$('hml').hidden=$('hmb').hidden=!v;"),
 ("$('kx').onclick=",open('pencere.js').read()+"$('kx').onclick="))
u=d(u,("'Ritim','Yaratık toplama'];","'Ritim','Yaratık toplama','Ulaşım simülatörü'];"),("13,14,15,16,12","13,14,29,15,16,12"))
# Bildirme bağlantıları ve sunucuya güvenmeden çalışan sayfa kuralları
from yasal import HUKUK,DESTEK
u=d(u,('@HUKUK@',HUKUK),('@DESTEK@',DESTEK),
 ('''Bu yorumu kaldır</button>`:''}</div>`''','''Bu yorumu kaldır</button>`:''}${x.u?`<p class="bil"><a href="${bildir(0,'Yorum: '+x.ad+', '+(bulG(id)?.n||id))}">Bu yorumu bildir</a></p>`:''}</div>`'''),
 ('''${bnz.length>1?`<div class="onz">''','''${g.own?'':`<p class="bil"><a href="${bildir(1,'Oyun: '+g.n)}">Telif ya da hata bildir</a></p>`}${bnz.length>1?`<div class="onz">'''))
# Xbox Game Pass ve EA Play düğmeleri: liste (uyelik.json, net/uyelik*.py) yalnız bir oyun açılınca iner. Türkçe sayfa Türkiye'nin, İngilizce sayfa ABD'nin listesini gösterir
u=d(u,('<section aria-label="Benzerleri">${','<section aria-label="Benzerleri">${srBol(g)}${'))
u=d(u,('<a class="b" href="https://store.steampowered.com/app/','<a class="b stb" href="https://store.steampowered.com/app/'),('rel="noopener">Steam</a>`:\'\'}</div>`','rel="noopener">Steam</a>`:\'\'}${psDug(g)}<span id="upl">${upas(id)}</span>${YNV&&g.kat&&!g.u&&(g.y||[]).some(y=>y===24||y===25)?`<button type="button" class="b" data-iln="oyun" data-i="${esc(id)}">Oyun arkadaşı bul</button>`:\'\'}<button type="button" class="b" data-frm="${esc(id)}">Forumda konuş</button></div>`'),
 ("const detay=(id,el)=>{",'''let UP=null,upIs=0;const upas=id=>{if(!UP){upIs||=js('uyelik.json').then(j=>{UP=j;if(acik&&$('upl'))$('upl').innerHTML=upas(acik)}).catch(()=>{upIs=0});return''}
 const o=Object.hasOwn(UP.o,id)?UP.o[id]:0,en=document.documentElement.lang==='en',f=o?en?o[2]??o[1]:o[1]:'';if(!f||!/^[A-Z0-9]{12}$/.test(o[0]))return'';
 const dg=(k,ad,c,p)=>c||p?`<a class="b upb ${k}" href="https://www.xbox.com/${en?'en-US':'tr-TR'}/games/store/x/${o[0]}" target="_blank" rel="noopener"><b>${ad}</b><small>${c&&p?'Konsol ve PC’de var':c?'Konsolda var':'PC’de var'}</small></a>`:'';
 return dg('gp','Xbox Game Pass',f.includes('k'),f.includes('p'))+dg('ea','EA Play',f.includes('e'),f.includes('f'))};
'''+open('fiyat.js').read()+'''const detay=(id,el)=>{'''),
 ('<section aria-label="Süre">','<section aria-label="Fiyat">${fySek(g)}</section>\n<section aria-label="Süre">'),('S.forEach((x,i)=>x.hidden=i!==n);','S.forEach((x,i)=>x.hidden=i!==n);fkSek();'),("a:K[id]?.a||Date.now()});","a:K[id]?.a||Date.now(),...ylEk(K[id],+$('ks').value)});hrYaz(id,$('khr').value,$('khb').value);draw();"),("$('kr').value=o?.p||'';","$('kr').value=o?.p||'';$('khr').value=HR[id]?.[0]??'';$('khb').value=HR[id]?.[1]||hrVb();"),("""${o.c?`<p class="m">${esc(o.c)}</p>`:''}</div>""","""${o.c?`<p class="m">${esc(o.c)}</p>`:''}${oynS(o)?'':sqDug(id)}</div>"""),("<p>${esc(String(x.c).slice(0,800))}</p>","<p>${spH(esc(String(x.c).slice(0,800)))}</p>"),("""</textarea></label><div class="sr"><button class="b ana" type="submit">Yorumu kaydet""","""</textarea></label><button type="button" class="b spk" data-spk="yc">Spoiler olarak gizle</button><div class="sr"><button class="b ana" type="submit">Yorumu kaydet"""),("<span>${n} oyun</span>`).join('')}</div></div>\n${[['Oynayacaklarım'","<span>${n} oyun</span>`).join('')}</div></div>${hdKutu()}${oyBant()}\n${[['Oynayacaklarım'"),
 ('${g.x?`<p>${esc(g.x)}</p>`:\'\'}<div id="tnt"></div>','${g.x?`<p>${esc(g.x)}</p>`:\'\'}<div id="tnt"></div>${g.own||fySek(g)?\'\':`<div id="fyt">${fyat(id)}</div>`}'))
# Ana sayfanın büyük oyunları: havuz (ozet.json: vit ve hv) her hafta yenilenir (net/veri_yaz.py), sayfa bu havuzdan her gün başka bir takım gösterir
u=d(u,("const kod=g=>g.own?'':","const kod=g=>g.own?'':g.c?'s'+g.id.slice(1):g.sk?'s'+g.sk:"),("if(k[0]==='n')g.nk=kn;else if(k[0]==='e')","if(k[0]==='s')g.sk=kn;else if(k[0]==='n')g.nk=kn;else if(k[0]==='e')"),
 ("const renkK=g=>RK[g.id]||(kod(g)?Kapak.renk(kod(g)):","const renkK=g=>RK[g.id]||OZ?.hv?.[g.id]?.[1]||(kod(g)&&!/^s/.test(kod(g))?Kapak.renk(kod(g)):"),
 ("const vitrin=()=>(OZ?.vit||[]).map(arsiv).filter(g=>g?.d);",'''const GNO=Math.floor((Date.now()-new Date().getTimezoneOffset()*6e4)/864e5);
// Listeyi n'lik takımlara böler, günün takımını verir; bütün takımlar gösterilmeden aynı oyun yeniden gelmez, her turda sıra yeniden karışır
const gunluk=(l,n)=>{if(l.length<=n)return l;const t=Math.ceil(l.length/n),c=Math.floor(GNO/t),z=s=>{let h=2166136261^c;for(const x of s)h=Math.imul(h^x.charCodeAt(0),16777619);h^=h>>>13;h=Math.imul(h,1540483477);return(h^h>>>15)>>>0},r=[...l].sort((a,b)=>z(a.id)-z(b.id)),b=GNO%t*n;return[...r.slice(b,b+n),...r.slice(0,Math.max(0,b+n-r.length))]};
const vitrin=()=>gunluk([...OZ?.vit||[],...Object.keys(OZ?.hv||{})].map(i=>arsiv(i)).filter(g=>g?.d&&!g.u),14);
const buyuk=g=>g.b||!!OZ?.hv?.[g.id];
const bicB=g=>{const b=bic(g),v=!g.b&&OZ?.hv?.[g.id];if(v&&/^\\d+\\/[\\w./-]+$/.test(v[0])){b.h='https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/'+(navigator.connection?.saveData?v[0].replace('_2x',''):v[0]);HVO[b.h]=[+v[2]||50,45]}return b};'''.replace('\\\\','\\')),
 ("up=all.filter(g=>g.d&&days(g.d)>=0&&(S[g.id]||g.h)).slice(0,12);const v=vitrin()","{const c=all.filter(g=>g.d&&days(g.d)>=0&&(S[g.id]||buyuk(g))),f=c.filter(g=>S[g.id]).slice(0,6),s=new Set([...f,...gunluk(c.filter(g=>!S[g.id]),12-f.length)]);up=c.filter(g=>s.has(g))}const v=vitrin()"),
 ("Kabuk1.kur(0,o.map(bic))","Kabuk1.kur(0,o.map(bicB))"),("all.filter(g=>g.b&&g.h&&g.d&&days(g.d)>0)","all.filter(g=>buyuk(g)&&g.d&&days(g.d)>0)"),(".slice(0,24).map(bic));",".slice(0,24).map(bicB));"),
 # Çıkan oyun Yaklaşanlar'dan düşer; arşivde ve takip listesinde kalır
 # Çıkmış oyun da takip edilir: indirime girince haber verilir
 ("const YT=innerWidth<800?","const YT=innerWidth<800||innerWidth>1240&&innerWidth<2001?"),
 ("for(const g of r){const h=head(g);","const ck=g=>mine&&g.kat&&!g.u;for(const g of mine?[...r.filter(g=>!ck(g)),...r.filter(ck)]:r){const h=ck(g)?'Çıkmış oyunlar':head(g);"),
 ("${frag(g,PB.get(id)?.[0]||OZ?.yt[id])}${g.own||cik?'':follow(g)}","${frag(g,PB.get(id)?.[0]||OZ?.yt[id])}${g.own?'':follow(g)}"),("${cik?'':`<div class=\"act\">${g.own","${cik&&p!==2?'':`<div class=\"act\">${g.own"),
 ("Henüz takip ettiğin oyun yok. Yaklaşanlar bölümünden bir oyunu takip et, geri sayımı burada görünsün.","Henüz takip ettiğin oyun yok. Bir oyunun sayfasındaki “Takip et” düğmesine bas; çıkışına kalan süreyi burada gör, indirime girince haberin olsun."),
 ("const draw=()=>{if(!ready)return;gms=null;","const draw=()=>{if(!ready)return;gms=null;inBak();"),("if(o)S[id]=o;else delete S[id];dirty[id]","if(o){S[id]=o;inYeni.add(id)}else delete S[id];dirty[id]"),
 ("all.filter(g=>(!mine||S[g.id])&&","all.filter(g=>(mine?S[g.id]:gelecek(g))&&"),
 ("y>'2027'?y:","y>YS?y:"),("const head=g=>","const YS=''+Math.max(2027,new Date().getFullYear()),YS1=''+(+YS+1);const head=g=>"),("(g.k>'2028'&&","(g.k>YS1&&"))
# Topluluk sayfası (meydan.*): menünün beşinci bölümü; eski bölümlerin sırası değişmez
u=d(u,("['tum','yakinda','takip','kutuphane'][Kabuk1.aktif]","['tum','yakinda','takip','kutuphane',tpAdr()][Kabuk1.aktif]"),("'Takipte ara','Bende ara']","'Takipte ara','Bende ara','Haber ara']"),("'Takip ettiklerinde ara','Kütüphanende ara']","'Takip ettiklerinde ara','Kütüphanende ara','Haberlerde ara']"),
 ("if(!i)arsivCiz();else if(i===3)","if(i===4){tpCiz();return}if(!i)arsivCiz();else if(i===3)"),("for(let i=0;i<4;i++)kirli.add(i)","for(let i=0;i<5;i++)kirli.add(i)"))
u=d(u,('OZ&&innerWidth>799?','OZ&&(innerWidth>2000||innerWidth>799&&innerWidth<1241)?'))
# Kütüphanem sayfası: kart ve üst kısım kitaplik.js'ten gelir
u=d(u,('/*DILJS*/',open('kitaplik.js').read()+open('tazele.js').read()+'/*DILJS*/'))
i=u.index('const kkart=([id,o])=>{');j=u.index('\n',i);u=u[:i]+'const kkart=x=>ktKart(x);'+u[j:]
i=u.index(' return`<div id="oz"><div id="sayi"><div><b>${say3(hep.length)}');j=u.index("${q.trim()?'':`<div class=\"ay\" id=\"oneri\">",i);u=u[:i]+' return`${ktUst({hep,oyn,h,p,en,B,sn,op})}\n'+u[j:]
u=d(u,("$('l3'),kutup());","$('l3'),kutup()),ktCiz();"),("const Kabuk1=Kabuk({dur:()=>stop,","const Kabuk1=Kabuk({gir:()=>ktHaz&&ktGir(),ayril:i=>pnAyril(i),dur:()=>stop,"),("const a=Kabuk1.aktif;$('q').placeholder=","const a=Kabuk1.yersiz?0:Kabuk1.aktif;$('q').placeholder="),
 ("if(!b)uyCiz()};","if(!b)uyCiz();ktGir()};"),("const uyYaz=h=>{const e=$('l3u');e.innerHTML=h;Kapak.bakan(Kabuk1.SY[3],e)};","const uyYaz=h=>{const e=$('l3u');e.innerHTML=h;Kapak.bakan(Kabuk1.SY[3],e);ktYaz()};"),
 ("const e=$('uyl');if(!e)return;e.innerHTML=(uyL","const e=$('uyl');if(!e)return;const yz=(uyL"),("Daha fazla üye göster</button>');Kapak.bakan(Kabuk1.SY[3],e)};","Daha fazla üye göster</button>');if(e.yz===yz)return;e.innerHTML=e.yz=yz;Kapak.bakan(Kabuk1.SY[3],e);ktCiz()};"),
 ("""`${BEN?'':'<div class="uyc"><p>Üye ol, kütüphanen""","""`<div class="uyar cam1"><label class="uya"><span>Üye ara</span>${svg4(KTI.ara)}<input id="uq" type="search" maxlength="20" autocomplete="off" placeholder="Üye ara" value="${esc(uyQ)}"></label>${BEN?'':'<div class="uyc"><p>Üye ol, kütüphanen"""),
 ("""'Moderatör paneli')+'</button>':''}<label class="uya">Üye ara<input id="uq" type="search" maxlength="20" autocomplete="off" value="${esc(uyQ)}"></label><div id="uyl">""","""'Moderatör paneli')+'</button>':''}</div><div id="uyl">"""))
# Bütün oyun kartları cam kart olur
# Hız: boş aramada adlar küçük harfe çevrilmez; öteki sekmelerin içeriği site boştayken hazırlanır, geçiş anına iş kalmaz
u=d(u,("&&low(g.n+' '+g.s).includes(ar))","&&(!ar||low(g.n+' '+g.s).includes(ar)))"),
 ("kirli.add(i);cizSayfa(Kabuk1.aktif)}","kirli.add(i);cizSayfa(Kabuk1.aktif);clearTimeout(hazZ);hazZ=setTimeout(()=>hazBos(()=>{if(document.hidden||Kabuk1.acik)return hazir1();agir();hazBos(()=>{seriler();hazir1()})}),900)}"),
 ("const draw=()=>{","let hazZ=0;const hazBos=self.requestIdleCallback?f=>requestIdleCallback(f,{timeout:3000}):f=>setTimeout(f,250),hazir1=()=>hazBos(()=>{if(Kabuk1.acik){clearTimeout(hazZ);hazZ=setTimeout(hazir1,1500);return}const i=[1,2].find(i=>kirli.has(i)&&i!==Kabuk1.aktif);if(i==null||document.hidden||document.querySelector('dialog[open]'))return;cizSayfa(i);if(i===1&&innerWidth>799&&!navigator.connection?.saveData){const l=[...document.querySelectorAll('#kadran1 canvas')];for(const c of new Set([...l.slice(0,6),...l.slice(-4)]))Kapak.ciz(c)}hazir1()});\nconst draw=()=>{"))
u=d(u,('return`<article class="card" ${krt(g,p)}><div class="cr">${box(g)}','return`<article class="card kuk" ${krt(g,p)}><div class="cr">${box(g)}${g.pc?`<span class="kuk-r" title="Steam yorumlarının olumlu oranı"><b>%${g.pc}</b><span>olumlu</span></span>`:\'\'}'),
 ("${g.pc?`<p class=\"pn\" title=\"Steam yorumlarının olumlu oranı\"><b>%${g.pc}</b>olumlu</p>`:''}${cik&&p!==2","${cik&&p!==2"),
 ("${g.own?'':`<p class=\"su\">${sureYazi(g)}</p>`}${g.s?","${!g.own&&sureYazi(g)?`<p class=\"su\">${svg4(KTI.saat)}<span>${sureYazi(g)}</span></p>`:''}${g.s?"),
 ('<a href="${esc(cal(g))}" target="_blank" rel="noopener">Google Takvim’e ekle</a>','<a class="b yv" href="${esc(cal(g))}" target="_blank" rel="noopener" title="Google Takvim’e ekle" aria-label="Google Takvim’e ekle">${svg4(KTI.takvim)}</a>'),
 ('<article class="card idk"','<article class="card kuk idk"'),
 ("if(dip||alt){msDip=true;e.scrollTop=e.scrollHeight}};","if(dip||alt){msDip=true;e.scrollTop=e.scrollHeight}tzMsj()};"),
 ("Üyeler bölümünden birinin sayfasına girip ona yazabilirsin.</p>')};","Üyeler bölümünden birinin sayfasına girip ona yazabilirsin.</p>');tzList()};"),
 (":'<p class=\"bos\">Soldan bir sohbet seç.",":svgMsj+'<span>Soldan bir sohbet seç."),("“Mesaj gönder” düğmesine bas.</p>'}</div></div>`);msDip","“Mesaj gönder” düğmesine bas.</span></p>'}</div></div>`);msDip"))
for ad,yeni in(('const uyKart=u=>','ktUyeK(u)'),('const ukart=([id,o],ortak)=>','ktUyeO([id,o],ortak)')):
 i=u.index(ad);j=u.index('\n',i);u=u[:i]+ad+yeni+';'+u[j:]
open('site-uye.js','w').write(u)
w=open('kabuk.html').read()
i=w.index('<dialog id="kd"');j=w.index('</dialog>',i)+9;w=w[:i]+open('pencere.html').read().strip()+w[j:]
w=d(w,('<main id="sayfalar">','<main id="sayfalar" class="acl">'),('<meta name="claude:search"','<meta name="description"'),('<style>/*CSS*/</style>','<style>/*CSS*/</style><script src="ayar.js"></script>'),
 (' <label id="ara">',' <div id="sag"><label id="ara">'),('</label></header>','<svg class="arb" viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" aria-hidden="true"><circle cx="10.500" cy="10.500" r="6.500"/><path d="m15.500 15.500 5 5"/></svg></label><button id="zl" type="button" aria-label="Bildirimler" aria-haspopup="dialog" aria-expanded="false"><svg viewBox="0 0 24 24" width="23" height="23" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 10a6 6 0 0 1 12 0c0 5 2 6.500 2 6.500H4S6 15 6 10z"/><path d="M10 20a2.300 2.300 0 0 0 4 0"/></svg><em hidden></em></button><button id="uy" aria-label="Giriş yap ya da üye ol"></button></div></header><div id="zlp" role="dialog" aria-label="Bildirimler" hidden></div>'),
 ('<button data-sek="1">Süre</button><button data-sek="2">Yorumlar</button><button data-sek="3">','<button data-sek="1">Fiyat</button><button data-sek="2">Süre</button><button data-sek="3">Yorumlar</button><button data-sek="4">'),
 ('<div class="bas"><h2>Takip ettiklerin</h2><button class="b" data-add="oyun">Oyun ekle</button></div>','<div class="bas" id="bas2"><h2>Takip ettiklerin</h2><button type="button" class="b tny" aria-label="Bu sayfayı tanıt">?</button><div class="stq"><button type="button" class="b" id="tkv">Takvime aktar</button><button class="b" data-add="oyun">Oyun ekle</button></div></div><div class="cb" id="tkk"><div class="pf" id="tks" role="group" aria-label="Takip bölümü"><button data-tk="ben" aria-pressed="true">Takip ettiklerin</button><button data-tk="ind" aria-pressed="false">İndirimler</button></div></div>'),
 ('<div id="l2"></div>','<div id="l2"></div><div id="ind" hidden><div class="bas" id="idz" role="group" aria-label="Süz ve sırala"></div><p class="m" id="idn" role="status"></p><div id="idl"></div></div>'),
 ('<div class="bas"><h2>Kütüphanem</h2>','<div class="bas" id="bas3"><h2>Kütüphanem</h2><button type="button" class="b tny" aria-label="Bu sayfayı tanıt">?</button>'),
 ('<div id="l3"></div>','<div class="cb" id="uyk"><div class="pf" id="uys" role="group" aria-label="Kütüphane bölümü"><button data-u="ben" aria-pressed="true">Kütüphanem</button><button data-u="uye" aria-pressed="false">Üyeler</button><button data-u="msj" aria-pressed="false">Mesajlar<em class="say" data-ok1 hidden></em></button></div></div><div id="l3"></div><div id="l3u" hidden></div>'),
 ('<button class="b ana" data-add="kut">Kütüphaneye ekle</button>','<div class="stq"><button type="button" class="b" id="stac" hidden>Steam’den aktar</button><button type="button" class="b" id="laac">Listeden aktar</button><button class="b ana" data-add="kut">Kütüphaneye ekle</button></div>'),('</main>',open('meydan.html').read().replace('<!--LISTE-->',open('liste.html').read().strip()).replace('<!--ARKADAS-->',open('arkadas.html').read().strip()).replace('<!--EKLER-->',open('ekler.html').read().strip())+'</main>'),('<h2 id="lb">','<div id="bugun" hidden><div class="bas"><h2>Bugün</h2><button class="b" data-tpg="akis">Hepsini gör</button></div><div id="bgi"></div></div><div class="kes"><section class="cam1 ksp"><h2>Oyna</h2><div><button type="button" class="kss" id="bukac" data-buac="1"><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM15 15.5h3v3h-3z"/></svg><b>Günün bulmacası</b><span id="bukt"></span><i>Oyna</i></button><button type="button" class="kss" id="onac" data-onac="1"><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3l2.2 5.8L20 11l-5.8 2.2L12 19l-2.2-5.8L4 11l5.8-2.2zM19 17v4M17 19h4"/></svg><b>Bana oyun öner</b><span>Vaktini ve ne istediğini söyle, sana üç oyun seçeyim.</span><i>Oyun öner</i></button><button type="button" class="kss" id="grac"><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18M12 7v5l3.5 2"/></svg><b>Hangisi önce çıktı?</b><span id="grat"></span><i>Oyna</i></button><button type="button" class="kss" id="ligac" data-yn="lig" hidden><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7 4h10v5a5 5 0 0 1-10 0zM7 6H4c0 3 1 4.5 3 5M17 6h3c0 3-1 4.5-3 5M12 14v4M8 20h8"/></svg><b>Bulmaca ligi</b><span>Her gün bulmacayı çöz, haftanın birincisi ol.</span><i>Sıralamaya bak</i></button></div></section><section class="cam1 ksp"><h2>Fırsatlar ve listeler</h2><div><button type="button" class="kss" id="bdac" data-yn="bedava" hidden><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 11h16v9H4zM3 7h18v4H3zM12 7v13M12 7c-5 0-5-4-2.5-4S12 7 12 7s0-4 2.5-4S17 7 12 7"/></svg><b>Şu an bedava</b><span id="bdat"></span><i>Bedava oyunlara bak</i></button><button type="button" class="kss" id="gpac" data-yn="gp" hidden><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 8h13l-3-3M20 16H7l3 3"/></svg><b>Game Pass’te değişenler</b><span id="gpat"></span><i>Listeye bak</i></button><button type="button" class="kss" data-yn="seri"><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 5h4v14H4zM10 5h4v14h-4zM16.5 5.8l3.6-.9 3 13.2-3.6.9z"/></svg><b>Oyun serileri</b><span>Bir serinin bütün oyunları, çıkış sırasıyla.</span><i>Serilere bak</i></button><button type="button" class="kss" data-kg="ac"><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 4v16M4 7h5v10H4zM15 7h5v10h-5z"/></svg><b>İki oyunu karşılaştır</b><span>Fiyat, süre ve puanlar yan yana.</span><i>Karşılaştır</i></button></div></section><section class="cam1 ksp"><h2>Birlikte</h2><div><button type="button" class="kss" id="kulac" data-yn="kulup" hidden></button><button type="button" class="kss" id="ilac" data-yn="ilan" hidden><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7M2.5 20c0-4 3-6 6.5-6s6.5 2 6.5 6M18.5 8v6M15.500 11h6"/></svg><b>Oyun arkadaşı bul</b><span>İlan aç ya da bir ekibe katıl, birlikte oynayın.</span><i>İlanlara bak</i></button><button type="button" class="kss" id="odac" data-yn="odul" hidden><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3a6 6 0 1 0 0 12 6 6 0 0 0 0-12M8.500 14l-1.500 7 5-2.500 5 2.500-1.500-7"/></svg><b>Gamerack Ödülleri</b><span id="odat"></span><i>Oy ver</i></button><button type="button" class="kss" data-tt="ac"><svg class="ksi" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 5h3M4 12h3M4 19h3M10 5h10M10 12h7M10 19h4"/></svg><b>Sıralama tablosu</b><span>Oyunları en iyiden en kötüye diz, resmini paylaş.</span><i>Tabloyu aç</i></button></div></section></div><div id="indm" hidden><div class="bas"><h2>Günün indirimleri</h2><button type="button" class="b" data-idg="1">Bütün indirimler</button></div><div id="indg"></div></div><h2 id="lb">'),('<dialog id="dlg"',open('uye.html').read()+open('ozet.html').read()+open('oner.html').read()+open('bulmaca.html').read()+open('ekler2.html').read()+open('bilgi.html').read()+open('panel.html').read()+open('kulup.html').read()+open('vitrin.html').read()+open('forum.html').read()+open('forum3.html').read()+open('tanit.html').read()+open('yedek.html').read()+open('steam.html').read()+'<dialog id="dlg"'))
# Arşiv: başlık satırında sıralama ve süzgeç düğmesi, türler tek satır
w=d(w,('<h2 id="lb">En bilinenler</h2>','<div class="bas" id="szb"><h2 id="lb">En bilinenler</h2><div class="stq"><span id="szr"></span><button type="button" class="b" id="szd" aria-expanded="false" aria-controls="tur0 sz"><svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/></svg><span>Süzgeç</span><em id="szn" hidden></em></button></div></div>'),('<div id="yuk" hidden>','<div id="sza" hidden></div><div id="yuk" hidden>'))
u=d(u,("$('yuk').hidden=!bekle();","szYaz();$('yuk').hidden=!bekle();"))
u=d(u,('<div id="tnt"></div>','<div id="tnt"></div><div id="blg"></div>'),('profilYaz(g);yorumCek?.(id);','profilYaz(g);blgAl(id);yorumCek?.(id);'),
 ("if(dr&&(dr==='y')!==u)return;","if(dr&&(dr==='y')!==u||TF&&!trUy(j))return;"),("im=JSON.stringify([suz?q:'',","TF=!!af.t,im=JSON.stringify([!!TRK.m,suz?q:'',"),("||yl||dr||pp||kr!=='bil')","||yl||dr||pp||af.t||kr!=='bil')"),
 ("${op('y','Yalnız çıkacak')}</select>","${op('y','Yalnız çıkacak')}</select><select id=\"z-t\" data-z=\"t\" aria-label=\"Türkçe desteği\">${op('','Türkçe desteği: hepsi')}${op('var','Türkçe olanlar')}${op('alt','Türkçe altyazılı')}${op('ses','Türkçe seslendirmeli')}</select>"),
 ("['d',dr],['s',kr]]","['d',dr],['t',af.t||''],['s',kr]]"),("$('yuk').hidden=!bekle();","if(af.t&&!TRK.m)trAl().then(()=>arsivCiz()).catch(()=>{});$('yuk').hidden=!bekle();"))
import hashlib
AA=SITE+'img/b/adres.json';KNET=open('kapak.js').read()
if os.path.exists(AA):KNET=open('net.js').read().replace('@A@',hashlib.sha256(open(AA,'rb').read()).hexdigest()[:10])+d(KNET,('o.w,o.h);c.dolu=1;','o.w,o.h);c.dolu=1;Net.iste(c);'),('const sil=c=>{c.iste=0;','const sil=c=>{c.iste=c.net=0;'),('drawImage(a,0,0);b.dolu=1}','drawImage(a,0,0);b.dolu=1;Net.iste(b)}'))
SN=sorted(__import__('glob').glob(SITE+'sahne/*.json'));SV=hashlib.sha256(b''.join(open(x,'rb').read() for x in SN)).hexdigest()[:10]
KNET+=open('sahne.js').read().replace('@N@',SV).replace('/*DEPOLAR*/',json.dumps(open('net/depo.txt').read().split(),separators=(',',':')))
KNET='const HVO={};'+d(KNET,("odak=u=>(ODK[","odak=u=>(HVO[u]||ODK["),("if(k.startsWith('img/'))return indir(k);","if(/^(img\\/|https:)/.test(k))return indir(k);if(k.startsWith('kap:s')){const u=await Net.yol(k.slice(4));if(!u)throw 0;const b=await indir(u),c=document.createElement('canvas');c.width=96;c.height=54;const x=c.getContext('2d');x.filter='blur(2px)';x.drawImage(b,0,0,96,54);b.close();return createImageBitmap(c)}"),
 # Kodu s ile başlayan kapaklar doğrudan Steam'den gelir; üst şeritte ötekiler de: birkaç kapak için toplu dosya boşuna inmez. Listelerde toplu dosya daha hızlı dolar
 ("const ciz=c=>{c.iste=1;if(c.dolu)return;","const ciz=c=>{c.iste=1;if(c.dolu)return;if(c.dataset.kap[0]==='s'||Net.dog(c)){Net.tek(c);return}"))
KNET=d(KNET,('.onz button,.uyb em>span','.onz button,.uyb em>span,.hbr,.sck,.gno,.lsl li,.lsr>i,.akh,.knm,.gmk,.f4ol button,.f4ok'))
KNET=d(KNET,("return{async yol(k)",'''const dog=c=>{const k=c.dataset.kap;return c.tops!==k&&!!c.closest(innerWidth<800?'#kadran,#kadran1':'#kadran')&&!navigator.connection?.saveData&&(!A||!!A[k]?.includes('/'))&&hedef(c)>(k[0]==='n'?300:400)};if(!navigator.connection?.saveData)adres();
let tn=0;const tb=[];const tek=async c=>{if(c.bek)return;c.bek=1;const k0=c.dataset.kap,s0=k0[0]==='s';if(tn>5)await new Promise(r=>tb.push(r));tn++;let b;try{if(c.isConnected&&c.iste&&!c.dolu){await(A||adres());if(s0||dog(c))b=await getir(k0)}}catch{}tn--;tb.shift()?.();c.bek=0;
 if(c.dataset.kap!==k0){b?.close();if(c.iste&&!c.dolu)Kapak.ciz(c);return}if(!s0&&!(b&&b.width/b.height>1.7)){b?.close();c.tops=k0;if(c.iste&&!c.dolu)Kapak.ciz(c);return}if(!b)return;
 if(c.isConnected&&c.iste&&!c.dolu){const w=Math.min(hedef(c),b.width);c.width=w;c.height=Math.round(w*187/400);const x=c.getContext('2d',{alpha:false});x.imageSmoothingQuality='high';x.drawImage(b,0,0,c.width,c.height);c.dolu=c.net=1;if(!document.documentElement.classList.contains('still'))c.animate([{opacity:0},{opacity:1}],260)}b.close()};
return{dog,tek,async yol(k)'''))
KBK=d(open('kabuk.js').read(),("'h2,.orn,#oz,.cb,.tur,.buyuk,article'","'h2,.orn,#oz,.cb,.tur,.buyuk,article:not(.kuk)'"),('const s=SY[i];if(Math.abs(i-poz)<.6)return;','if(i===3&&is.gir?.())return;const s=SY[i];if(Math.abs(i-poz)<.6)return;'),("{if(g.h.startsWith('img/')){$('yedek')","{if(/^(img\\/|https:)/.test(g.h)){$('yedek')"),('const zemin=async g=>{if(zk===g.h)return;','''// Büyük görsel, panel yerine oturmadan işlenmez; yoksa açılış animasyonu takılır
const durgun=()=>new Promise(r=>{const t0=performance.now(),f=()=>pn.x>.985||!pn.t||performance.now()-t0>900?r():setTimeout(f,40);f()});let zid='';const zemin=async g=>{if(zid===g.id)return;zid=g.id;if(g.h.startsWith('img/'))return zemin1(g);zk='';const on=zemin1(g),m=await Sahne.bul(g,()=>zid===g.id,durgun);await on;if(zid!==g.id||!m)return;
 const alt=[...ark.children];m.style.position='absolute';m.style.top=m.style.left=0;ark.append(m);otur();oynat(m,[{opacity:0,transform:'scale(1.08)'},{opacity:1,transform:'none'}],{duration:900});setTimeout(()=>alt.forEach(x=>x.remove()),1000)};
const zemin1=async g=>{if(zk===g.h)return;'''))
KBK=d(KBK,(' onload="this.style.opacity=1"',''),("</div>`;const c=kap.querySelector('canvas');","</div>`;kap.querySelector('img')?.addEventListener('load',e=>{e.target.style.opacity=1});const c=kap.querySelector('canvas');"),("[x,y]=odak(m.getAttribute('src'))","[x,y]=m.odk||odak(m.getAttribute('src'))"))
# Kaydırma yeri her karede ölçülmez, kaydırma olayından alınır: tarayıcı aynı karede iki kez yerleşim hesaplamaz
# Renk akışı: bkz. uye.css ".kyk". Listeye inilmiş sayfada süzgeç ve alt bölüm de yumuşak geçer
KBK=d(KBK,("document.documentElement.style.setProperty('--c',rk);","SY.forEach((s,i)=>s.classList.toggle('kyk',!s.hidden&&(i>1||KY[i]>innerHeight*.3)));document.documentElement.style.setProperty('--c',rk);"),("kd.style.height=KW*215/460+20+'px';","kd.style.height=KW*215/460+20+'px';if(!no)$('sayfalar').classList.remove('acl');"))
KBK=d(KBK,("const dongu=t=>{","/* Gelen sayfanın ekranın altında kalan listesi, sayfa yerine oturana dek dizilmez */\nconst yolac=s=>s.classList.remove('yol');SY.slice(0,2).forEach(s=>{for(const n of['touchstart','wheel','keydown','focusin'])s.addEventListener(n,()=>yolac(s),{capture:true,passive:true})});\nconst KY=SY.map(()=>0);SY.forEach((s,i)=>s.addEventListener('scroll',()=>{KY[i]=s.scrollTop},{passive:true}));\nconst dongu=t=>{"),("if(s.hidden){s.hidden=false;is.sayfa(i);","if(s.hidden){if(i<2&&KY[i]<2&&!az())s.classList.add('yol');s.hidden=false;is.sayfa(i);KY[i]=s.scrollTop;"),("s.style.willChange=a?","if(a>.03&&i<2&&KY[i]<2&&!az())s.classList.add('yol');if(a<.002&&i<2&&!s.yz&&s.classList.contains('yol'))s.yz=setTimeout(()=>{s.yz=0;if(i===aktif)yolac(s)},140);s.style.willChange=a?"),("const k0=SY[0].scrollTop,k1=SY[1].scrollTop,","const k0=KY[0],k1=KY[1],"),("s:SY[kis(Math.round(poz),0,3)].scrollTop","s:KY[kis(Math.round(poz),0,3)]"))
KBK=d(KBK,("'Takip','Kütüphanem'],ADR=['tum','yakinda','takip','kutuphane']",'''"Takip","Kütüphanem","Topluluk"],SKS=["Oyunlar","Yakında","Takip","Kitaplık","Topluluk"],SEY=i=>`<b class="gu">${SEK[i]}</b><b class="dk">${SKS[i]}</b><sup hidden></sup>`,ADR=['tum','yakinda','takip','kutuphane','topluluk']'''),
 ('SEK.map((s,i)=>`<button data-i="${i}">${s}<sup hidden></sup></button>`)','SEK.map((s,i)=>`<button data-i="${i}">${SEY(i)}</button>`)'),("SEK.map(s=>`<span>${s}<sup hidden></sup></span>`)","SEK.map((s,i)=>`<span>${SEY(i)}</span>`)"),
 ("for(let i=0;i<3;i++)if(x<=T[i+1].x)return i+(x-T[i].x)/(T[i+1].x-T[i].x);return 3+(x-T[3].x)/T[3].w}","for(let i=0;i<4;i++)if(x<=T[i+1].x)return i+(x-T[i].x)/(T[i+1].x-T[i].x);return 4+(x-T[4].x)/T[4].w}"),
 ("const i=kis(Math.floor(p),0,2);","const i=kis(Math.floor(p),0,3);"),("aktif=kis(i,0,3);","aktif=kis(i,0,4);"),("b=T[3].x;if(x<a)","b=T[4].x;if(x<a)"),("kis(pozu(x),0,3),i=Math.min(2,p|0)","kis(pozu(x),0,4),i=Math.min(3,p|0)"),
 ("p>3?3+(p-3)*.3:p","p>4?4+(p-4)*.3:p"),("const i=kis(p|0,0,2);","const i=kis(p|0,0,3);"),("KY[kis(Math.round(poz),0,3)]","KY[kis(Math.round(poz),0,4)]"))
# Ayrıntı açılırken arkadaki sayfa yeniden boyanmaz, stili baştan hesaplanmaz; örtülen sıvı zemin dondurulur
KBK=d(KBK,("$('ust').inert=$('sayfalar').inert=true}$('kapat').focus({preventScroll:true});","$('ust').inert=true}pa.tabIndex=-1;$('kapat').focus({preventScroll:true});$('sayfalar').setAttribute('aria-hidden','true');"),
 ("$('ust').inert=$('sayfalar').inert=false;","$('ust').inert=false;$('sayfalar').removeAttribute('aria-hidden');"),
 ("s.style.willChange=a?'transform':'';","const wc=a||pn.x>0?'transform':'';if(s.style.willChange!==wc)s.style.willChange=wc;"),
 ("ark.style.borderRadius=`${Math.min(38,yol*.4)}px ${Math.min(38,yol*.4)}px 0 0`;","const br=yol>24?'38px 38px 0 0':'';if(ark.style.borderRadius!==br)ark.style.borderRadius=br;"),
 ("if(Sivi&&!ortulu&&","if(Sivi&&!ortulu&&!(pn.t===1&&pn.x>.3&&!pk)&&"))
# Yönetim, moderatör ve destek sayfaları hiçbir sekmeye ait değildir: o sayfalarda sekme camı kaybolur
KBK=d(KBK,("let sur=null,aktif=0,poz=0;","const gz=yay(1,170,18);let sur=null,aktif=0,poz=0,ysz=false;"),("const git=(i,h)=>{","const git=(i,h)=>{if(ysz)is.ayril(i);"),
 ("const p=k.b-(e.clientX-k.x)/innerWidth-k.v/innerWidth*.16;","const p=k.b-(e.clientX-k.x)/innerWidth-k.v/innerWidth*.16;if(ysz&&Math.round(p)===aktif){mx.t=T[aktif].x;mw.t=T[aktif].w;return}"),
 ("const YY=[bz,","const YY=[gz,bz,"),("ile(mx,dt);ile(mw,dt);","gz.t=ysz&&aktif===3&&!sur?0:1;ile(gz,dt);const gx=Math.max(0,gz.x);ile(mx,dt);ile(mw,dt);"),
 ("lw=gn-Math.min(gn*.16,yas*.3),","lw=(gn-Math.min(gn*.16,yas*.3))*gx,"),("+esn.x*3,bh-5);","+esn.x*3,bh-5)*gx;"),
 ("len:V.len=[R.x+lx,R.y+R.h/2,lw/2,lh/2]","len:V.len=gx>.03?[R.x+lx,R.y+R.h/2,lw/2,lh/2]:[-999,-999,0,0]"),
 ("return{yaz,akit,","return{get yersiz(){return ysz&&aktif===3},ayir(v){if(ysz===v)return false;ysz=v;TB.forEach((b,n)=>n===aktif&&!v?b.setAttribute('aria-current','page'):b.removeAttribute('aria-current'));uyan();return true},yaz,akit,"))
# Büyütülen pencerede fare ve ekran ölçüleri pencerenin kendi ölçüsüne çevrilir
CAM=d(open('cam.js').read(),("const r=pf.getBoundingClientRect(),x=e.clientX-r.left,y=e.clientY-r.top;","const r=pf.getBoundingClientRect(),z=r.width/pf.offsetWidth||1,x=(e.clientX-r.left)/z,y=(e.clientY-r.top)/z;"),
 ("const r=s.getBoundingClientRect(),w=","const r0=s.getBoundingClientRect(),z=r0.width/s.offsetWidth||1,innerWidth=self.innerWidth/z,innerHeight=self.innerHeight/z,r={left:r0.left/z,top:r0.top/z,bottom:r0.bottom/z,width:r0.width/z},w="))
# Büyük afişler: 3840 genişliğe kadar görsel, ekranın gerçek çözünürlüğünde çizim (img/afis; telefona ve düşük bellekli aygıta afis/k)
KNET=d(KNET,('/hero\\/(.+)\\.jpg/','/afis\\/(?:k\\/)?(.+)\\.webp/'))
SV2=d(open('sivi.js').read(),('k=Math.min(1,1440/hw)','k=olcek(hw,mh,dik)'),
 # Küçültme düzeyi elle hesaplanır: cam kenarında komşu piksel farkı yanıltıp tırtık yapıyordu
 ('return texture(t,q,b).rgb;','return textureLod(t,q,max(0.,log2(z.x*float(textureSize(t,0).x)/R.x)-.25)+b).rgb;'),
 ('const kasa=new Map()','const olcek=(w,h,dik)=>{gen=innerWidth*oran;const k=Math.max(gen/w,innerHeight*oran*(dik?DH:.95)/h)*1.08;return k>.85?1:k};let gen=0;const kasa=new Map()'),
 ('Math.sqrt(1.35e6/(innerWidth*innerHeight))','enc(innerWidth>900&&matchMedia("(pointer:fine)").matches?4e6:1.35e6)'),
 ('const boy=()=>{','const enc=n=>Math.sqrt(n/(innerWidth*innerHeight)),enaz=()=>Math.min(.9,enc(1.35e6)),boy=()=>{'),
 ('oran>.9){tavan=Math.max(.9,oran*.8)','oran>enaz()+.01){tavan=Math.max(enaz(),oran*.8)'),
 ('if(dik!==(dik=innerWidth<innerHeight)&&simdi)','if((dik!==(dik=innerWidth<innerHeight)||innerWidth*oran>gen*1.3)&&simdi)'))
u=d(u,('<h4>Yorumlar ve puanlar</h4>','<div id="icb"></div><h4>Yorumlar ve puanlar</h4>'),('<section aria-label="Bilgi">','<section aria-label="Bilgi"><div id="ipb"></div>'),('yorumCek?.(id);\n','yorumCek?.(id);if(!g.own)icCek(id);\n'),
 ('>Forumda konuş</button>','>Forumda konuş</button>${fySek(g)?`<button type="button" class="b" data-fa="1" id="fab">${faYazi(id)}</button>`:\'\'}${g.own?\'\':\'<button type="button" class="b" data-kg="oyun">Karşılaştır</button>\'}'))
w=d(w,('/*CSS*/',css+open('uye.css').read()+open('pencere.css').read()+open('meydan.css').read()+open('fiyat.css').read()+open('kart.css').read()+open('zil.css').read()+open('indirim.css').read()+open('ozet.css').read()+open('oner.css').read()+open('liste.css').read()+open('steam.css').read()+open('aktar.css').read()+open('arkadas.css').read()+open('bulmaca.css').read()+open('ekler.css').read()+open('kulup.css').read()+open('vitrin.css').read()+open('forum.css').read()+open('tanit.css').read()+open('yedek.css').read()+open('profil.css').read()+open('forum3.css').read()+open('kitaplik.css').read()+open('tazele.css').read()+open('forum4.css').read()+open('bilgi.css').read()+open('panel.css').read()+open('duzen.css').read()),('/*DIPNOT*/',dip.replace('ziyaretçiler yazar','üyeler yazar')),('/*KAYNAK*/',kay),('/*SIVI*/',KNET.replace('/*ODAK*/',open('odak-uye.json').read())+SV2),('/*KABUK*/',CAM+KBK),('/*SITE*/',u))
w=d(w,('`img/hero/${g.id}.jpg`','`img/afis/${AFK}${g.id}.webp`'),('const bic=g=>',"const AFK=screen.width*(devicePixelRatio||1)>=1700&&Math.min(screen.width,screen.height)>600&&!(navigator.deviceMemory<4)&&!navigator.connection?.saveData?'':'k/';const bic=g=>"))
assert w.count('Oyun Arşivi')==4;w=w.replace('Oyun Arşivi','Gamerack')
LG=open('logo/satir.svg').read()
w=d(w,('<h2 id="lb1">Çıkış takvimi</h2>','<h2 id="lb1">Çıkış takvimi</h2><button type="button" class="b tny" aria-label="Bu sayfayı tanıt">?</button>'))
w=d(w,('<div id="marka"><b id="logo">','<div id="marka">'+LG+'<b id="logo">'),('<footer><b>Gamerack</b>','<footer><b class="altlg">'+LG+'Gamerack</b><p class="altp"><button type="button" class="b" id="tnac">Tanıtım turunu aç</button><button type="button" class="b" id="tnip">Bölüm ipuçlarını yeniden göster</button></p>'),('<title>Gamerack</title>','<title>Gamerack</title><link rel="icon" href="logo/simge.svg" type="image/svg+xml"><link rel="icon" href="logo/simge-64.png" sizes="64x64"><link rel="apple-touch-icon" href="logo/simge-180.png">'))
# İmza kaldırıldı; yasal sayfalar ve bağlantıları (yasal.py)
YB=lambda c:'<nav class="'+c+'" aria-label="Yasal bilgiler"><a href="yasal.html#kosullar">Kullanım koşulları</a><a href="yasal.html#gizlilik">Gizlilik ve KVKK</a><a href="yasal.html#telif">Telif bildirimi</a><a href="yasal.html#iletisim">İletişim</a></nav>'
w=d(w,('</b><span class="by">@IMZA@</span></div>','</b></div>'),('<div><span class="by">@IMZA@</span>','<div>'),('</p></div></div></footer>','</p>'+YB('ysl').replace('</nav>','<a href="#destek">Destek</a></nav>')+'<p class="tlf">© 2026 Gamerack. Oyun görselleri, adları ve logoları hak sahiplerine aittir.</p></div></div></footer>'),
 ('Oyunlarına yazdığın kişisel notları da yalnız sen görürsün.</p>','Oyunlarına yazdığın kişisel notları da yalnız sen görürsün.</p><p class="m" id="usk">Üye olarak <a href="yasal.html#kosullar" target="_blank" rel="noopener">kullanım koşullarını</a> kabul edersin. Verilerini nasıl kullandığımızı <a href="yasal.html#gizlilik" target="_blank" rel="noopener">gizlilik metninde</a> okuyabilirsin.</p>'),
 ("$('usn').hidden=!y;","$('usn').hidden=$('usk').hidden=!y;"))
from yasal import yaz as yasal_yaz
yasal_yaz(SITE,LG)
for x in('games.json','hepsi','img','profil'):
    if not os.path.lexists(SITE+x):os.symlink('/home/user/oyun-takip/'+x,SITE+x)
import hashlib,glob
H=hashlib.sha256()
for f in['games.json']+sorted(glob.glob('hepsi/*',root_dir=SITE)+glob.glob('profil/*',root_dir=SITE)):H.update(open(SITE+f,'rb').read())
D=H.hexdigest()[:10];w=d(w,('<script src="ayar.js"></script>','<script>'+open('surum.js').read().replace('@D@',D)+'</script><script src="ayar.js"></script>'))

# Yazı tipi: başlıklar Gabarito, geri kalan her yer Onest. Dosyalar sitenin kendisinde (yazi/)
import shutil
os.makedirs(SITE+'yazi',exist_ok=True)
for f in glob.glob('yazi/*.woff2')+glob.glob('yazi/*.txt'):shutil.copy(f,SITE+f)
i,j=w.index('<style>')+7,w.index('</style>');c=w[i:j]
c=re.sub(r'font-family:Archivo[^;}]*','font-family:Gabarito,Onest,sans-serif',c);c=re.sub(r'font-stretch:\d+%;?','',c);c=re.sub(r'font-weight:8[58]0','font-weight:800',c)
c=c.replace('letter-spacing:-.008em;word-spacing:.07em','letter-spacing:-.02em;word-spacing:-.04em').replace('Archivo','Onest');w=w[:i]+open('yazi/yazi.css').read()+c+w[j:]
w,n=re.subn(r'<link[^>]*fonts\.g[^>]*>\s*','',w);assert n>=2,n;assert 'Archivo' not in w
w=d(w,('<style>','<link rel="preload" href="yazi/gabarito-latin.woff2" as="font" type="font/woff2" crossorigin><link rel="preload" href="yazi/onest-latin.woff2" as="font" type="font/woff2" crossorigin><style>'))

# Dil: Türkçe sayfa index.html, ondan üretilen İngilizce sayfa en.html. Yeni bir yazı dil/en.json'da yoksa üretim durur
import subprocess
DB=lambda k:'<nav class="dil'+k+'" aria-label="Dil / Language"><a href="./" lang="tr" hreflang="tr" data-dil="tr" title="Türkçe" aria-current="true">TR</a><a href="en.html" lang="en" hreflang="en" data-dil="en" title="English">EN</a></nav>'
w=d(w,('<div id="sag">','<div id="sag">'+DB(' ust')),('<div id="sahne">','<div id="sahne">'+DB(' orta')),('<div class="ic"><div id="bugun"','<div class="ic">'+DB(' liste')+'<div id="bugun"'),('<button class="b" id="play">',DB('')+'<button class="b" id="play">'),
 ('<title>Gamerack</title>','<title>Gamerack</title><link rel="alternate" hreflang="tr" href="https://gamerack.org/"><link rel="alternate" hreflang="en" href="https://gamerack.org/en.html">'),
 ('/*DILJS*/',"document.addEventListener('click',e=>{const a=e.target.closest('[data-dil]');if(!a||e.ctrlKey||e.metaKey||e.shiftKey)return;e.preventDefault();try{localStorage['oyun.dil']=a.dataset.dil}catch{}if(!a.hasAttribute('aria-current'))location.href=a.getAttribute('href')+location.hash});"))
tr=w;yl=json.load(open('dil/yamalar-en.json'));en=w
for a,b in yl:
    assert a in en,('yama',a);en=en.replace(a,b)
open('/tmp/en-once.html','w').write(en)
subprocess.run(['node','dil/cevir.js','/tmp/en-once.html','dil/en.json','/tmp/en.html'],check=True);en=open('/tmp/en.html').read()
en=re.sub(r"toLocale(Date|Time|)String\('tr'",r"toLocale\1String('en'",en)
en=d(en,('<html lang="tr">','<html lang="en">'),('<script src="ayar.js"></script>','<script src="ayar.js"></script><script>'+open('dil/calisma-en.js').read().replace('/*OYUN*/',json.dumps(json.load(open('dil/oyun-en.json')),ensure_ascii=False,separators=(',',':')))+'</script>'))
for a,b in(('kosullar','terms'),('gizlilik','privacy'),('telif','copyright'),('iletisim','contact')):en=en.replace('yasal.html#'+a,'legal.html#'+b)
assert 'yasal.html' not in en
assert en.count('</a> .')==4;en=en.replace('</a> .','</a>.')
en=en.replace(' title="Türkçe" aria-current="true">',' title="Türkçe">').replace(' title="English">',' title="English" aria-current="true">')
# İlk gelişte tarayıcı dilleri arasında Türkçe yoksa İngilizce sayfa açılır; elle yapılan seçim hep önce gelir
w=d(w,('<meta charset="utf-8">','''<meta charset="utf-8"><script>'''+open('tasi.js').read().strip()+'''</script><script>try{const d=localStorage['oyun.dil'];if(d?d==='en':!/bot|crawl|spider/i.test(navigator.userAgent)&&![].concat(navigator.languages||navigator.language).some(x=>/^tr/i.test(x)))location.replace('en.html'+location.search+location.hash)}catch{}</script>'''))
en=d(en,('<meta charset="utf-8">','<meta charset="utf-8"><script>'+open('tasi.js').read().strip()+'</script>'))
# İçerik güvenlik kuralı: yalnız bu sayfanın kendi betikleri (özetiyle) çalışır, yalnız bilinen adreslere bağlanılır
import base64
KORU="if(self!==top){document.documentElement.style.display='none';try{top.location=location.href}catch{}}"
GOR='https://shared.akamai.steamstatic.com https://i.ytimg.com https://raw.githubusercontent.com';SU=re.search(r"url:'(https://[^']+)'",open(SITE+'ayar.js').read())[1]
def csp(h):
    assert not re.search(r'<[a-z][^<>]*\son[a-z]+="',h),re.search(r'<[a-z][^<>]*\son[a-z]+="[^"]*"',h)[0][-120:]
    h=h.replace('<meta charset="utf-8">','<meta charset="utf-8"><script>'+KORU+'</script>',1)
    o=' '.join("'sha256-"+base64.b64encode(hashlib.sha256(x.encode()).digest()).decode()+"'" for x in re.findall(r'<script>(.*?)</script>',h,re.S))
    return h.replace('<meta charset="utf-8">',f'''<meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'self' {o}; style-src 'self' 'unsafe-inline'; font-src 'self'; img-src 'self' data: blob: {GOR}; connect-src 'self' {SU} {GOR} https://www.cheapshark.com; frame-src https://www.youtube-nocookie.com; base-uri 'none'; form-action 'self'; object-src 'none'; upgrade-insecure-requests"><meta name="robots" content="noimageindex">''',1)
# Bağlantı önizlemesi (WhatsApp, Discord): oyun görseli kullanılmaz, yalnız logo
OG=lambda u,l,t,m:f'<link rel="canonical" href="https://gamerack.org/{u}"><meta property="og:type" content="website"><meta property="og:site_name" content="Gamerack"><meta property="og:locale" content="{l}"><meta property="og:title" content="{t}"><meta property="og:description" content="{m}"><meta property="og:url" content="https://gamerack.org/{u}"><meta property="og:image" content="https://gamerack.org/logo/simge-512.png"><meta property="og:image:width" content="512"><meta property="og:image:height" content="512"><meta name="twitter:card" content="summary">'
w=d(w,('<title>Gamerack</title>','<title>Gamerack: oyun arşivi, çıkış takvimi ve forum</title>'+OG('','tr_TR','Gamerack, oyun arşivi ve topluluğu','250 binden fazla oyunun arşivi, kişisel oyun kütüphanen, çıkış takvimi ve oyuncu forumu.')))
w=d(w,('<nav class="ysl" aria-label="Yasal bilgiler">','<nav class="ysl" aria-label="Sayfalar"><a href="oyun/">Oyun dizini</a><a href="oyun/takvim/">Çıkış takvimi</a><a href="konu/">Forum konuları</a></nav><nav class="ysl" aria-label="Yasal bilgiler">')) # düz sayfalar yalnız Türkçe
en=d(en,('<title>Gamerack</title>','<title>Gamerack: game archive, release calendar and forum</title>'+OG('en.html','en_US','Gamerack, game archive and community','An archive of over 250,000 games, your own game library, a release calendar and a player forum.')))
AC=open('dil/acik-en.json').read()
assert '@IMZA@' not in w+en and open('imza.txt').read() not in w+en
V=hashlib.sha256((w+en+AC).encode()).hexdigest()[:10];w=csp(w.replace('@S@',V));en=csp(en.replace('@S@',V))
os.makedirs(SITE+'dil',exist_ok=True);open(SITE+'dil/en.json','w').write(AC);open(SITE+'en.html','w').write(en)
os.makedirs(SITE+'uye',exist_ok=True);open(SITE+'index.html','w').write(w);open(SITE+'surum.txt','w').write(V);open(SITE+'gorsel.js','w').write(open('gorsel.js').read())
print('üyelikli',V,D,len(w.encode()))
