// ---- Tanıtım turu: siteye ilk kez gelen tarayıcıda bir kez kendiliğinden sorulur, sonra sayfanın altındaki düğmeyle açılır
// oyun.tur: 0 = ilk ziyaret başka bir adrese geldi, ana sayfada sorulacak; 1 = soruldu. Daha önce gelenlere ve depo kapalıysa kendiliğinden açılmaz
const TN={i:0,a:[],oto:(()=>{try{const t=localStorage['oyun.tur'];if(t==='1'||/bot|crawl|spider/i.test(navigator.userAgent))return false;if(t===undefined&&Object.keys(localStorage).some(k=>k.startsWith('oyun.')&&k!=='oyun.dil'))return false;localStorage['oyun.tur']='0';return true}catch{return false}})()};
const tnAd=()=>{const s=i=>document.querySelector(`#taban button:nth-child(${i})`);return[
{b:'Gamerack’e hoş geldin',p:'Oyunları bulup takip edebileceğin, oynadıklarını saklayabileceğin bir yer. Nerede ne var, kısaca göstereyim mi?'},
{e:()=>[$('ara')],b:'Oyun ara',p:'Aklındaki oyunu buradan bul. Oyuna dokununca fiyatını, fragmanını ve ne kadar sürdüğünü görürsün.'},
{e:()=>[document.querySelector('.kes')],k:1,b:'Ne oynasam diyorsan',p:'Sana oyun önereyim, günün bulmacasını çöz ya da bir serinin bütün oyunlarına bak. Hepsi ana sayfada.'},
{e:()=>[s(2),s(3)],b:'Çıkacak oyunlar ve takip',p:'Yakında çıkacakları burada görürsün. Bir oyunu takip edersen çıkışına kaç gün kaldığı takip listende durur.'},
{e:()=>[s(4)],b:'Kütüphanen',p:'Oynadıklarını ve oynayacaklarını ekle, puan ver, not yaz. Steam kütüphaneni de buradan aktarabilirsin.'},
{e:()=>[s(5)],b:'Topluluk',p:'Haberler, forum, üye listeleri ve oyun arkadaşı ilanları burada.'},
{e:()=>[$('zl'),$('uy')],b:BEN?'Bildirimler ve hesabın':'Bildirimler ve üyelik',p:BEN?'Takip ettiğin oyun indirime girince zilde görürsün. Yanındaki düğme hesabını açar.':'Takip ettiğin oyun indirime girince zilde görürsün. Üye olursan listelerin her cihazında seninle gelir, üyelik ücretsiz.'}]};
const tnKay=()=>document.getElementById('s0');
const tnYer=()=>{if(!$('tnd').open)return;const a=TN.a[TN.i],l=(a.e?.()||[]).filter(e=>e?.getClientRects().length),W=innerWidth,H=innerHeight,c=$('tnk'),h=c.offsetHeight,w=c.offsetWidth,i=$('tni');if(a.k&&l[0]){const s=tnKay();s.scrollTop+=l[0].getBoundingClientRect().top-document.querySelector('header').getBoundingClientRect().bottom-24}
 i.classList.toggle('yok',!l.length);if(!l.length){i.style.cssText=`width:0;height:0;transform:translate(${W/2}px,${H/2}px)`;c.style.transform=`translate(${(W-w)/2}px,${Math.max(14,(H-h)/2)}px)`;return}
 const r=l.map(e=>e.getBoundingClientRect()),p=6,x=Math.max(4,Math.min(...r.map(r=>r.left))-p),y=Math.max(4,Math.min(...r.map(r=>r.top))-p),x2=Math.min(W-4,Math.max(...r.map(r=>r.right))+p),y2=Math.min(H-h-32,Math.max(...r.map(r=>r.bottom))+p),alt=y2>y+30;
 const B=alt?y2:Math.min(H-4,Math.max(...r.map(r=>r.bottom))+p);i.style.cssText=`width:${x2-x}px;height:${B-y}px;transform:translate(${x}px,${y}px)`;c.style.transform=`translate(${Math.max(14,Math.min(W-w-14,(x+x2-w)/2))}px,${alt?B+16:Math.max(14,y-h-16)}px)`};
const tnCiz=()=>{const a=TN.a[TN.i],n=TN.a.length-1,son=TN.i===n,s=tnKay();if(!a.k&&s.scrollTop)s.scrollTop=0;$('tns').textContent=TN.i?`${TN.i} / ${n}`:'';$('tnt').textContent=a.b;$('tnp').textContent=a.p;
 $('tnb').innerHTML=!TN.i?'<button type="button" class="b ana" data-tn="1">Turu başlat</button><button type="button" class="b" data-tn="x">Gerek yok</button>':son?`${BEN?'':'<button type="button" class="b ana" data-tn="uye">Üye ol</button>'}<button type="button" class="b${BEN?' ana':''}" data-tn="x">Siteye geç</button><button type="button" class="b" data-tn="-1">Geri</button>`:'<button type="button" class="b ana" data-tn="1">İleri</button><button type="button" class="b" data-tn="-1">Geri</button><button type="button" class="b" data-tn="x">Turu bitir</button>';tnYer();$('tnt').focus({preventScroll:true})};
const tnGit=d=>{const i=TN.i+d;if(i<0||i>=TN.a.length)return;TN.i=i;tnCiz()};
const tnAc=i=>{TN.oto=false;try{localStorage['oyun.tur']='1'}catch{}if(Kabuk1.aktif)Kabuk1.git(0);TN.a=tnAd();TN.i=i;$('tnd').showModal();tnCiz()};
$('tnd').addEventListener('click',e=>{const v=e.target.closest('[data-tn]')?.dataset.tn;if(!v)return;if(v==='x'||v==='uye'){$('tnd').close();if(v==='uye')girisAc('uye')}else tnGit(+v)});
$('tnd').addEventListener('close',()=>{tnKay().scrollTop=0});
$('tnd').addEventListener('keydown',e=>{const y={ArrowRight:1,ArrowLeft:-1}[e.key];if(y&&TN.i){e.preventDefault();tnGit(y)}});
addEventListener('resize',tnYer);$('tnac').onclick=()=>tnAc(1);
// Kişi o arada bir şeye başladıysa araya girilmez; bir sonraki gelişinde sorulur
if(TN.oto){let el=false;for(const o of['pointerdown','keydown','wheel'])addEventListener(o,()=>{el=true},{capture:true,once:true,passive:true});ilk.then(()=>setTimeout(()=>{if(TN.oto&&!el&&!document.hidden&&!Kabuk1.aktif&&!Kabuk1.acik&&!document.querySelector('dialog[open]')&&!location.hash)tnAc(0)},1400)).catch(()=>{})}
