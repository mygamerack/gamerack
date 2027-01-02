// ---- Tanıtım: ana sayfada ilk gelene sorulan tur + her bölüme ilk girişte o bölümün kısa ipuçları. Başlıktaki soru işaretiyle yeniden açılır
// oyun.tur: 0 = ilk ziyaret başka bir adrese geldi, ana sayfada sorulacak; 1 = soruldu. oyun.ipucu: {bölüm:1}, hep:1 = kendiliğinden açılmasın. Depo kapalıysa hiçbiri kendiliğinden açılmaz
const TN={i:0,a:[],y:'',oto:0,el:0,ner:'',t:0,ip:null,ilk:false,hazir:false,kay:[]};
try{localStorage['oyun.ipucu']??='{}';TN.ip=L.get('oyun.ipucu',{});if(/bot|crawl|spider/i.test(navigator.userAgent))TN.ip=null;const t=localStorage['oyun.tur'];if(TN.ip&&t!=='1'&&(t==='0'||!Object.keys(localStorage).some(k=>k.startsWith('oyun.')&&k!=='oyun.dil'&&k!=='oyun.ipucu'))){localStorage['oyun.tur']='0';TN.ilk=true}}catch{TN.ip=null}
const tnS=i=>`#taban button:nth-child(${i})`;
const TNB={
ana:()=>[['','Gamerack’e hoş geldin','Oyunları bulup takip edebileceğin, oynadıklarını saklayabileceğin bir yer. Nerede ne var, kısaca göstereyim mi?'],
 ['#ara','Oyun ara','Aklındaki oyunu buradan bul. Oyuna dokununca fiyatını, fragmanını ve ne kadar sürdüğünü görürsün.'],
 ['#bukac+#onac','Ne oynasam diyorsan','Sana oyun önereyim, günün bulmacasını çöz ya da bir serinin bütün oyunlarına bak. Hepsi ana sayfada.'],
 [tnS(2)+'+'+tnS(3),'Çıkacak oyunlar ve takip','Yakında çıkacakları burada görürsün. Bir oyunu takip edersen çıkışına kaç gün kaldığı takip listende durur.'],
 [tnS(4),'Kütüphanen','Oynadıklarını ve oynayacaklarını ekle, puan ver, not yaz. Steam kütüphaneni de buradan aktarabilirsin.'],
 [tnS(5),'Topluluk','Haberler, forum, üye listeleri ve oyun arkadaşı ilanları burada.'],
 ['#zl+#uy',BEN?'Bildirimler ve hesabın':'Bildirimler ve üyelik',BEN?'Takip ettiğin oyun indirime girince zilde görürsün. Yanındaki düğme hesabını açar.':'Takip ettiğin oyun indirime girince zilde görürsün. Üye olursan listelerin her cihazında seninle gelir, üyelik ücretsiz.']],
yak:()=>[['#dug1','Beğendiğini takip et','Takip ettiğin oyunun çıkışına kaç gün kaldığı Takip sayfasında durur.'],
 ['#kadran1','Öne çıkanlar','En çok beklenen oyunlar bu şeritte. Yana kaydır, birini seç.'],
 ['#pf1+#mon1','Çıkış takvimi','Yaklaşan bütün oyunlar ay ay sıralı. Platform ya da ay seçerek daraltabilirsin.']],
tak:()=>[['#l2','Takip listen','Takip ettiğin oyunlar çıkış tarihine göre burada durur. Biri indirime girince zilde görürsün.'],
 ['#tkv','Takvimine aktar','Çıkış günlerini telefonunun takvimine ekler, bir gün önce de hatırlatır.'],
 ['#tks','İndirimler de burada','Yandaki bölümde şu an indirimde olan oyunlar var.']],
ind:()=>[['#idz','İndirimleri süz','Steam ve Xbox indirimleri bir arada. Mağazayı seç, sıralamayı değiştir.'],
 ['#idl','Fiyatın ayrıntısı','Bir oyuna dokun, Fiyat bölümünde eski fiyatlarını ve öbür mağazaları karşılaştır.']],
kut:()=>[['#bas3 .stq','Oyunlarını ekle','Tek tek ekleyebilir, Steam kütüphaneni ya da başka mağazalardaki oyun listeni bir kerede aktarabilirsin.'],
 ['.hdk','Yıllık hedefin','Bu yıl kaç oyun bitireceğini seç, ilerlemeni gör. Bekleyen oyunların varsa sıradakini de önerir.'],
 ['.dfk','Günlük ve harcama','Hangi gün ne oynadığını ve oyunlara ne kadar verdiğini burada tutarsın.'],
 ['#uys','Üyeler ve mesajlar','Başkalarının kütüphanelerine buradan bakar, mesajlarını buradan okursun.']],
uye:()=>[['.uya','Üye ara','Arkadaşının üye adını yaz, kütüphanesini bul.'],
 ['#uyl .uyb','Üyenin sayfasını aç','Bir üyeye dokununca oynadıkları, puanları ve ortak oyunlarınız açılır.']],
kisi:()=>[['.uyp','Üyenin sayfası','Kütüphanesi, puanları ve seviyesi burada. Takip edersen yaptıkları arkadaş akışına düşer.'],
 ['.ksk','Zevk uyumunuz','Puanlarınız ve sevdiğiniz türler ne kadar benziyor, burada görürsün.']],
msj:()=>BEN?[['#msl','Mesajların','Konuşmaların burada durur. Yenisi için Üyeler bölümünden birinin sayfasını aç.']]:[],
top:()=>[['#tph','Haberler','Oyun dünyasından son haberler. Habere dokununca kaynağında açılır.'],
 ['#tpus','Kısa yollar','Arkadaş akışı, oyun arkadaşı ilanları, oyun serileri ve üye listeleri bu düğmelerde.'],
 ['.tpb2+#tpl','Forum','Son konuşulan konular. Soru sorabilir, yanıt yazabilirsin.'],
 ['#tpg .cvk','Kim burada?','Şu an çevrimiçi olan üyeleri görürsün.']],
haber:()=>[['#tpn .hbg>*','Bütün haberler','Başlığa dokununca haber kendi sitesinde açılır. Aradığın oyunu yukarıdaki arama kutusuna yazabilirsin.']],
forum:()=>[['.frm-bt','Bölümler','Her bölümün konu sayısını ve son yazılanı burada görürsün. Renkli nokta, okumadığın bir şey var demek.'],
 ['.f4n','Forumun sayfaları','Neler yeni bütün bölümlerdeki son yazıları tek sırada gösterir. Kupalar sayfasında ayın en çok yardım edenleri var.'],
 ['.f4os','Her oyunun forumu','Bir oyun seç, konuları, incelemeleri ve soruları tek sayfada gör.'],
 ['.frm-ctl','Konuları süz','Sırasını değiştir, yalnız okumadıklarını ya da takip ettiklerini göster.'],
 ['.bll','Bölümler','Genel sohbetten oyun önerilerine, konular bölümlere ayrılır. Birini seçince yalnız o bölüm kalır.'],
 ['#tpus','Ara ya da konu aç','Gelişmiş arama ile eski yazıları bul. Yeni konu ile sen de yaz. Yanıt gelince zilde görürsün.']],
konu:()=>[['.frm-ust .sr','Konuyu takip et','Yeni yanıtlar zile düşer. Yazdığın konuları kendiliğinden takip edersin.'],
 ['.f4dz','Yanıtları sırala','En yeni ya da en beğenilen yanıtları başa al. Yeni yanıtlar sayfayı yenilemeden gelir.'],
 ['.frm-tp','Tepki ver','Beğen ya da oku açıp başka bir tepki seç. Tepkini ve adını herkes görür.'],
 ['#tpc .frm-ed','Yazını biçimlendir','Kalın yaz, liste yap, bağlantı ekle. @ yazıp bir üyenin adını seçersen ona haber gider.']],
yaz:()=>[['#tpf .tpb','Konuna ekle','İstersen konuya bir oyun bağla ya da küçük bir anket koy.']],
yeni:()=>[['#tpny .knl','Neler yeni','Bütün bölümlerdeki son konu ve yanıtlar. Yenisi gelince üstte bir düğme çıkar. Bir başlığın üstünde bekle ya da telefonda basılı tut, konunun başını gör.']],
kupa:()=>[['.f4sr','En çok yardım edenler','Çözüm seçilen ve faydalı bulunan yanıtlar puan kazandırır. Her ay sıfırdan başlar.'],
 ['.f4kl','Kupalar','Forumda yazdıkça kazanırsın. Ne kadar kaldığını çubuk gösterir.']],
fara:()=>[['#f3a','Yazıları ara','Kelime yaz, istersen yazanı, bölümü ve tarihi de seç. Hem konularda hem yanıtlarda arar.']],
dst:()=>[['#pni .pnb .b.ana','Ekibe yaz','Sorununu, önerini ya da şikâyetini buradan anlat. Moderatörlere ya da yalnız yönetime yazmayı seçersin.'],['#pni .tls','Yanıtı takip et','Talebe dokununca konuşma açılır. Yanıt gelince zil haber verir.']],
pyon:()=>[['.pnl,#pnsec','Yönetici paneli','Üyeler, ekip, duyurular, ayarlar ve destek talepleri bu menüde.'],['.pnsl','Bekleyen işler','Sayıya dokununca o işin sayfası açılır.']],
pmod:()=>[['.pnl,#pnsec','Moderatör paneli','Bildirilen yazılar, destek talepleri, üyeler ve kayıtlar bu menüde.'],['.pnsl','Bekleyen işler','Sayıya dokununca o işin sayfası açılır.']],
fmod:()=>[['#tpmo','Moderasyon','Bildirilen yazılar, moderatörler ve kimin ne yaptığı burada.']],
anket:()=>[['#tpr .ank1,#tpr .akg>:first-child','Günün anketi','Her gün yeni bir soru gelir. Oy verince sonucu görürsün, eskiler aşağıda durur.']],
liste:()=>[['#lsg .srs','Üye listeleri','Üyelerin hazırladığı oyun listeleri. En yenilere ya da en beğenilenlere bak.'],
 ['#tpus','Kendi listeni yap','En iyi 10 korku oyunun gibi bir liste hazırla, istersen paylaş.']],
ark:()=>[['#aku','Arkadaş akışı','Takip ettiğin üyelerin oynadıkları, bitirdikleri ve puanladıkları burada akar.'],
 ['#aky .cvk','Kimi takip ediyorsun?','Yeni birini takip etmek için Üyeler bölümünden sayfasını aç.']],
odul:()=>[['.odk','Oy ver','Her dalda bir oyun seçersin, oylama bitene kadar da değiştirebilirsin. Sıralama 5 oydan sonra görünür.']],
bedava:()=>[['#yng .bdg .b','Süresi dolmadan al','Mağazada bedava aldığın oyun sende kalır. Yenisi gelince sağ üstteki zil haber verir.']],
gp:()=>[['#yng .gpb','Gelenler ve gidenler','Ayrılacak oyunlar en üstte. Takip ettiğin bir oyun ayrılacaksa zil haber verir.']],
lig:()=>[['#yng .blo,#yng .srs','Bulmaca ligi','Her gün bulmacayı çöz, puanın kendiliğinden eklensin. Hafta pazartesi yeniden başlar.']],
tablo:()=>[['.ttg','Sıralama tablosu','En iyiler S sırasına, beğenmediklerin D sırasına. Oyunu sürükle ya da önce oyuna, sonra sıraya dokun.'],
 ['#tti [data-tt=res]','Resim olarak paylaş','Tablon bitince resmini indir ya da arkadaşlarına gönder.']],
kiyas:()=>[['.kgk','Yan yana gör','İki oyun seç; fiyat, süre ve puanlarını karşılaştır.']],
kulup:()=>[['.klb','Ayın oyunu','Bütün üyeler bu ay aynı oyunu oynuyor. Katıl, bitirince “Bitirdim” düğmesine bas.'],
 ['.klg,.kls .b.ana','Gelecek ayı sen seç','Oynamak istediğin oyuna oy ver. Ay başında en çok oy alan oyun kazanır.']],
gunluk:()=>[['.glt','Oyun günlüğün','Hangi gün ne oynadığın takvimde görünür. Bir güne dokununca o günün kayıtları açılır.'],
 ['#glf .sr','Kayıt ekle','Oyunu ve süreyi yaz, kaydet. İşaretlemediğin sürece yalnız sen görürsün.']],
sirala:()=>[['.sql,#sqi .bz','Sıranı kur','Bekleyen oyununa dokun, sıraya girsin. Oklarla yerini değiştirirsin.'],
 ['#sqi [data-df=cark]','Karar veremediysen çarkı çevir','Çark bekleyen oyunlarından birini senin yerine seçer.']],
harca:()=>[['#hri .hrg,#hri .hrs','Ne kadar harcadın?','Oyunlara ödediğin tutarı yaz, saatinin kaça geldiğini gör. Bunu yalnız sen görürsün.']],
ilan:()=>[['#yng .srs','İlanlara bak','Oynadığın platformu seç, sana uyan ilana katıl.'],
 ['#tpus','İlan aç','Oyunu ve kaç kişi aradığını yaz. Biri katılınca zilde görürsün.']],
seri:()=>[['#yng .lsk','Seriyi aç','Oyunlar çıkış sırasıyla gelir. Kütüphanende olanlar işaretli görünür.'],
 ['#ara','Seri ara','Aradığın serinin adını buraya yaz.']],
seri1:()=>[['.srz','Ne kadarı bitti?','Kütüphanende bitirdiğin oyunlar burada sayılır.'],['.lsl li','Sırayla oyna','Oyunlar çıkış sırasıyla dizili. Dokununca oyunun sayfası açılır.']],
oyun:()=>[['#kim .sr','Takip et ya da ekle','Takip edersen çıkışını ve indirimini kaçırmazsın. Oynadıysan kütüphanene ekle, puan ver.'],
 ['#blg .pcs','Bilgisayarın kaldırır mı?','Parçalarını bir kez seç, her PC oyununda sonucu burada gör.'],
 ['#fab','Fiyat alarmı kur','İstediğin fiyatı yaz, oyun o fiyata inince zilde görürsün.'],
 ['#sek','Oyunun bölümleri','Fiyatları karşılaştır, kaç saatte bittiğine bak, ipuçlarını ve yorumları oku, benzer oyunları bul.']],
bul:()=>[['#bug','Tahmin et','Bir oyun adı yaz ve seç. Renkler cevaba ne kadar yaklaştığını gösterir, sekiz hakkın var.']],
sira:()=>[['.grg','Hangisi daha eski?','Önce çıkan oyuna dokun. Yanlış yapana kadar sürer, günün turu herkese aynı gelir.']],
oner:()=>[['#ons','Ne istediğini söyle','Vaktini ve canının ne çektiğini seç, sana uyan üç oyun gelsin.']]};
// Şu an hangi bölüm ekranda? Boşsa ipucu yok
const tnNer=()=>{const d=[...document.querySelectorAll('dialog[open]')].filter(x=>x.id!=='tnd').pop();if(d)return{bud:'bul',grd:'sira',ond:'oner',gld:'gunluk',sqd:'sirala',hrd:'harca',ttd:TT.res?'':'tablo',kgd:'kiyas'}[d.id]||'';if(!$('zlp').hidden)return'';if(Kabuk1.acik)return'oyun';const a=Kabuk1.aktif;
 return a===0?'ana':a===1?'yak':a===2?idG?'ind':'tak':a===3?{ben:'kut',uye:'uye',kisi:'kisi',msj:'msj',dst:PN.no?'':'dst',yon:pnEkip()&&PN.g==='ozet'?'p'+PN.t:''}[UG]||'':({akis:'top',haber:'haber',forum:'forum',konu:'konu',yaz:'yaz',anket:'anket',ark:'ark',ara:'fara',mod:'fmod',yeni:'yeni',kupa:'kupa',liste:LS.g==='hep'?'liste':''}[tpG]??(tpG==='ek'?YN.g==='ilan'&&IL2.yaz?'':YN.g==='seri'&&YN.s?'seri1':YN.g:''))};
const tnEl=s=>{if(!s)return[];const l=[],p=s.split('+');for(const x of p){const e=[...document.querySelectorAll(x)].find(e=>{const r=e.getBoundingClientRect();return r.width>20&&r.height>10&&getComputedStyle(e).visibility!=='hidden'});if(e)l.push(e)}return l};
const tnKayan=e=>{for(let p=e.parentElement;p&&p!==document.body;p=p.parentElement)if(p.scrollHeight>p.clientHeight+4&&/auto|scroll/.test(getComputedStyle(p).overflowY))return p};
const tnYer=kay=>{if(!$('tnd').open)return;const a=TN.a[TN.i],l=tnEl(a[0]),W=innerWidth,H=innerHeight,c=$('tnk'),h=c.offsetHeight,w=c.offsetWidth,i=$('tni');
 if(kay===true&&l[0]){const k=tnKayan(l[0]);if(k){if(!TN.kay.some(x=>x[0]===k))TN.kay.push([k,k.scrollTop]);const us=Math.max(k.getBoundingClientRect().top,k.classList.contains('s')?document.querySelector('header').getBoundingClientRect().bottom:0)+24,r=l.map(e=>e.getBoundingClientRect()),t=Math.min(...r.map(r=>r.top)),b=Math.max(...r.map(r=>r.bottom));if(t<us||b>H-h-40)k.scrollTop+=t-us}}
 i.classList.toggle('yok',!l.length);if(!l.length){i.style.cssText=`width:0;height:0;transform:translate(${W/2}px,${H/2}px)`;c.style.transform=`translate(${(W-w)/2}px,${Math.max(14,(H-h)/2)}px)`;return}
 const r=l.map(e=>e.getBoundingClientRect()),p=6,x=Math.max(4,Math.min(...r.map(r=>r.left))-p),y=Math.max(4,Math.min(...r.map(r=>r.top))-p),x2=Math.min(W-4,Math.max(...r.map(r=>r.right))+p),tam=Math.min(H-4,Math.max(...r.map(r=>r.bottom))+p),y2=Math.min(H-h-32,tam),ust=tam>H-h-32&&y>h+30,alt=!ust&&y2>y+30,B=alt?y2:tam;
 i.style.cssText=`width:${x2-x}px;height:${B-y}px;transform:translate(${x}px,${y}px)`;c.style.transform=`translate(${Math.max(14,Math.min(W-w-14,(x+x2-w)/2))}px,${alt?B+16:Math.max(14,y-h-16)}px)`};
const tnCiz=()=>{const a=TN.a[TN.i],ana=TN.y==='ana',n=TN.a.length-(ana?1:0),s=ana?TN.i:TN.i+1,son=s===n,d=(v,t,k='')=>`<button type="button" class="b${k}" data-tn="${v}">${t}</button>`;$('tns').textContent=s&&n>1?`${s} / ${n}`:'';$('tnt').textContent=a[1];$('tnp').textContent=a[2];
 $('tnb').innerHTML=!s?d(1,'Turu başlat',' ana')+d('hep','Gerek yok'):ana?son?(BEN?'':d('uye','Üye ol',' ana'))+d('x','Siteye geç',BEN?' ana':'')+d(-1,'Geri'):d(1,'İleri',' ana')+d(-1,'Geri')+d('x','Turu bitir'):(son?d('x','Anladım',' ana'):d(1,'İleri',' ana'))+(TN.i?d(-1,'Geri'):'')+(son?'':d('x','Kapat'))+(!TN.i&&TN.oto?d('hep','Bütün ipuçlarını kapat'):'');tnYer(true);$('tnt').focus({preventScroll:true})};
const tnGit=d=>{const i=TN.i+d;if(i<0||i>=TN.a.length)return;TN.i=i;tnCiz()};
const tnIsle=k=>{if(!TN.ip)return;TN.ip={...L.get('oyun.ipucu',{}),[k]:1};L.set('oyun.ipucu',TN.ip)};
const tnAc=(y,i=0,oto=0)=>{const a=TNB[y]?.().filter(x=>!x[0]||tnEl(x[0]).length);if(!a?.length)return false;if(y==='ana'){TN.ilk=false;try{localStorage['oyun.tur']='1'}catch{}}tnIsle(y);Object.assign(TN,{a,y,i:Math.min(i,a.length-1),oto,kay:[]});$('tnd').showModal();tnCiz();return true};
$('tnd').addEventListener('click',e=>{const v=e.target.closest('[data-tn]')?.dataset.tn;if(!v)return;e.stopPropagation();if(/\d/.test(v))return tnGit(+v);if(v==='hep')tnIsle('hep');$('tnd').close();if(v==='uye')girisAc('uye')});
$('tnd').addEventListener('close',()=>{for(const[k,t]of TN.kay)k.scrollTop=t;TN.kay=[]});
$('tnd').addEventListener('keydown',e=>{e.stopPropagation();const y={ArrowRight:1,ArrowLeft:-1}[e.key];if(y&&(TN.y!=='ana'||TN.i)){e.preventDefault();tnGit(y)}});
addEventListener('resize',()=>tnYer(true));
$('tnac').onclick=()=>{$('s0').scrollTop=0;tnAc('ana',1)};
$('tnip').onclick=()=>{TN.ip={};L.set('oyun.ipucu',TN.ip);tnIsle('ana');say('Bölümlere girdikçe ipuçları yeniden çıkacak.')};
document.addEventListener('click',e=>{if(!e.target.closest?.('.tny'))return;if(!tnAc(tnNer()))say('Bu sayfada gösterilecek ipucu yok.')});
for(const o of['pointerdown','keydown','wheel','touchmove'])addEventListener(o,()=>{TN.el=Date.now()},{capture:true,passive:true});
// Bölüme girildikten sonra ekran durulunca açılır. Kişi 8 saniye boyunca bir şeyle uğraşıyorsa araya girilmez, bir sonraki girişte denenir
ilk.then(()=>setTimeout(()=>{TN.hazir=true},900)).catch(()=>{});
setInterval(()=>{if(document.hidden||!TN.hazir)return;const y=tnNer(),s=Date.now();if($('tnd').open){if(y!==TN.y)$('tnd').close();else tnYer();return}if(y!==TN.ner){TN.ner=y;TN.t=s;return}const g=s-TN.t;if(!y||!TN.ip||TN.ip.hep||TN.ip[y]||g<1100||g>8000||s-TN.el<900||q.trim()||/^(INPUT|TEXTAREA|SELECT)$/.test(document.activeElement?.tagName)&&document.activeElement.value)return;if(y==='ana'){if(!TN.ilk)return}if(g<4200&&TNB[y]().some(x=>x[0]&&!tnEl(x[0]).length))return;tnAc(y,0,1)},400); // içerik geç gelirse adımlar için 4 saniyeye kadar beklenir
