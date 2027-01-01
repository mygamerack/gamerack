// ---- Çevrimiçi üyeler ve üye kartı (uyekart.sql). Veritabanı kurulumu yapılmadıysa (VAR=false) hiçbiri görünmez
let VAR=null,GOR,CO=null,varT=0;
// Sayfa açık ve önde iken iki dakikada bir "buradayım" der; beş dakika ses çıkmayan üye çevrimiçi sayılmaz
const varYaz=async()=>{if(!BEN||!sb||document.hidden||VAR===false||Date.now()-varT<6e4)return;varT=Date.now();try{GOR=await iyi(sb.rpc('burdayim'));VAR=true;if(GOR&&!L.get('oyun.cev')){L.set('oyun.cev',1);say('Üyeler artık çevrimiçi olduğunu görebilir. Hesabındaki gizlilik ayarlarından kapatabilirsin.')}}catch(e){if(e?.code==='PGRST202')VAR=false}};
setInterval(varYaz,12e4);document.addEventListener('visibilitychange',()=>{if(!document.hidden)varYaz()});
const varGit=async()=>{varT=0;GOR=undefined;if(BEN&&sb&&VAR)try{await sb.rpc('gidiyorum')}catch{}};
const coCek=async()=>{if(VAR===false)return;try{CO=await mrpc('topluluk_ozet',{});VAR=true}catch(e){if(e?.code==='PGRST202'){VAR=false;CO=null}}tpYaz()};
const kisiD=(u,c)=>`<button type="button" class="cvu${c?' cev':''}" data-tpu="${esc(u.ad)}"><span class="cva">${av(u.ad,'',u.id)}</span><b>${esc(u.ad)}</b></button>`;
const simH=()=>{if(!CO)return'';const s=CO.simdi||[],g=CO.gun||[],n=+CO.simdi_n||0;
 return`<section class="cam1 cvk"><h3>Çevrimiçi üyeler<em>${say3(n)}</em></h3>${s.length?`<div class="cvl">${s.map(u=>kisiD(u,1)).join('')}</div>${n>s.length?`<p class="m">ve ${say3(n-s.length)} üye daha</p>`:''}`:'<p class="m">Şu an çevrimiçi üye yok.</p>'}${g.length?`<h4>Son 24 saatte gelenler</h4><div class="cvl kuc">${g.map(u=>kisiD(u)).join('')}</div>`:''}</section>`};
const aktH=()=>{if(!CO)return'';const s=CO.simdi||[],a=CO.aktif||[];return`<section class="cam1 cvk"><h3>Ayın aktif üyeleri</h3>${a.length?`<ol class="cvo">${a.map(u=>`<li>${kisiD(u,s.some(x=>x.id===u.id))}<span>${say3(+u.yazi)} yazı${+u.begeni?`, ${say3(+u.begeni)} beğeni`:''}</span></li>`).join('')}</ol>`:'<p class="m">Bu ay henüz yazan olmadı. İlk sırayı sen al.</p>'}<p class="m cvt">Toplam ${say3(+CO.uye||0)} üye${CO.yeni?`, en yeni üye <button type="button" data-tpu="${esc(CO.yeni.ad)}">${esc(CO.yeni.ad)}</button>`:''}</p></section>`};

// Üye kartı: fareyle adın üstünde durunca, dokunmatikte ada dokununca açılır
const KRT=new Map;let krZ=0,krK=0,krEl=null,krNo=0,krDok=false;const uykrt=document.createElement('div');uykrt.id='uykrt';uykrt.hidden=true;uykrt.setAttribute('role','dialog');document.body.append(uykrt);
const krSec='[data-kart],[data-tpu],[data-uye]',krAd=e=>e.dataset.kart||e.dataset.tpu||e.dataset.uye;
const krCek=ad=>{const k=KRT.get(ad);if(k&&Date.now()-k.t<45e3)return k.p;const p=mrpc('uye_kart',{kim:ad});KRT.set(ad,{t:Date.now(),p});p.catch(()=>KRT.delete(ad));return p};
const krH=u=>{const sen=u.id===ben,k=u.kit,kp=(k?.kapak||[]).filter(i=>typeof i==='string').map(bulG).filter(Boolean).slice(0,4);
 return`<div class="kru">${av(u.ad,' orta',u.id)}<div><b class="kra">${esc(u.ad)}</b><p class="rzs"><span data-rz="${u.id}"></span></p><p class="krs${u.simdi?' cev':''}">${u.simdi?'<i></i>Şu an çevrimiçi':u.t?`Son görülme: ${krZam(u.t)}`:`${new Date(u.olus).toLocaleDateString('tr',{month:'long',year:'numeric'})} tarihinden beri üye`}</p></div></div>
<dl class="krn"><div><dd>${say3(+u.konu)}</dd><dt>konu</dt></div><div><dd>${say3(+u.yanit)}</dd><dt>yanıt</dt></div><div><dd>${say3(+u.begeni)}</dd><dt>beğeni</dt></div>${k?`<div><dd>${say3(+k.oyun)}</dd><dt>oyun</dt></div>${+k.saat?`<div><dd>${say3(+k.saat)}</dd><dt>saat</dt></div>`:''}`:''}</dl>
${kp.length?`<div class="krp">${kp.map(g=>`<span>${box(g)}</span>`).join('')}</div>`:k?'':'<p class="m">Kütüphanesi gizli</p>'}
${u.simdi||u.t?`<p class="m">${new Date(u.olus).toLocaleDateString('tr',{month:'long',year:'numeric'})} tarihinden beri üye</p>`:''}
<div class="krd"><button type="button" class="b ana" data-krt="profil">${sen?'Üye sayfama git':'Profili aç'}</button>${u.yaz&&YENI!==false?'<button type="button" class="b" data-krt="mesaj">Mesaj gönder</button>':''}${+u.konu?'<button type="button" class="b" data-krt="konu">Forum konuları</button>':''}</div>`};
const krZam=t=>{const d=Math.floor((Date.now()-new Date(t))/6e4);return d<60?`${Math.max(d,1)} dakika önce`:yonZ(t,1)};
const krKapat=()=>{clearTimeout(krZ);clearTimeout(krK);krNo++;krEl=null;if(!uykrt.hidden){uykrt.hidden=true;uykrt.innerHTML=''}};
const krAc=async(el,ad)=>{const no=++krNo;krEl=el;let u;try{u=await krCek(ad)}catch(e){if(e?.code==='PGRST202')VAR=false;if(no===krNo){krEl=null;if(krDok)uyeGit(ad)}return}if(no!==krNo||!el.isConnected)return;if(!u){krEl=null;return krDok&&say('Bu üye artık yok.')}
 uykrt.dataset.ad=u.ad;uykrt.setAttribute('aria-label',u.ad);uykrt.innerHTML=krH(u);uykrt.hidden=false;ekBas();for(const c of uykrt.querySelectorAll('canvas'))Kapak.ciz(c);const r=(el.matches('.kns,.uyb')?el.querySelector('.av')||el:el).getBoundingClientRect(),w=uykrt.offsetWidth,h=uykrt.offsetHeight,alt=r.bottom+10+h<innerHeight-8,ust=r.top-10-h>8;
 uykrt.style.left=Math.max(10,Math.min(innerWidth-w-10,r.left))+'px';uykrt.style.top=(alt?r.bottom+10:ust?r.top-10-h:Math.max(8,innerHeight-h-8))+'px';if(!stop&&!matchMedia('(prefers-reduced-motion:reduce)').matches)uykrt.animate([{opacity:0,transform:`translateY(${alt?-8:8}px) scale(.97)`},{opacity:1,transform:'none'}],{duration:260,easing:'cubic-bezier(.2,.9,.25,1)'})};
document.addEventListener('pointerover',e=>{if(e.pointerType!=='mouse'||VAR===false||!sb&&!UA.url)return;if(uykrt.contains(e.target)){clearTimeout(krK);return}const el=e.target.closest?.(krSec);if(el&&el===krEl){clearTimeout(krK);return}clearTimeout(krZ);if(el){krDok=false;krZ=setTimeout(()=>{clearTimeout(krK);krAc(el,krAd(el))},uykrt.hidden?380:220)}if(krEl){clearTimeout(krK);krK=setTimeout(krKapat,300)}});
document.documentElement.addEventListener('pointerleave',()=>{clearTimeout(krZ);if(krEl)krK=setTimeout(krKapat,300)});
document.addEventListener('pointerdown',e=>{krDok=e.pointerType!=='mouse';if(!uykrt.hidden&&!uykrt.contains(e.target))krKapat();else clearTimeout(krZ)},true);
document.addEventListener('click',e=>{const el=e.target.closest?.('[data-tpu]');if(!krDok||!el||VAR===false||uykrt.contains(el))return;e.stopPropagation();e.preventDefault();krAc(el,krAd(el))},true);
document.addEventListener('scroll',e=>{if(!uykrt.contains(e.target))krKapat()},true);addEventListener('popstate',krKapat);
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&!uykrt.hidden){e.stopPropagation();krKapat()}},true);
uykrt.addEventListener('click',e=>{const b=e.target.closest('[data-krt]'),ad=uykrt.dataset.ad;if(!b)return;e.stopPropagation();krKapat();if(b.dataset.krt==='profil')uyeGit(ad);else if(b.dataset.krt==='mesaj')msjGit(ad);else forumAc({k:ad})});
$('hca').onchange=async e=>{const v=e.target.checked;try{await iyi(sb.rpc('gorunme_ayar',{acik:v}));GOR=v;KRT.clear();$('hh').textContent=v?'Çevrimiçi olduğun artık görünüyor.':'Artık çevrimiçi görünmüyorsun. Son görülme zamanın da silindi.';coCek()}catch(x){e.target.checked=!v;$('hh').textContent=hata(x)}};
