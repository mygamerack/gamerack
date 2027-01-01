// ---- Bana oyun öner: birkaç soruya göre en bilinen 9.000 oyundan üç öneri. Her şey tarayıcıda hesaplanır; kütüphane doluysa beğenilen oyunlara benzeyenler öne geçer
let onL=[],onGor=new Set,onNo=0,onInd=null;const onS={z:'',t:[],p:'',i:'',...L.get('oyun.ons',{})};
const ONZ=[['','Fark etmez'],['a','Birkaç saat'],['b','Bir hafta sonu'],['c','Birkaç hafta'],['d','Uzun süre oynarım']],ONA={a:[0,6],b:[5,16],c:[15,45],d:[40,1e9]};
const ONT=[['h','Hikâyesi güçlü',[18,1]],['a','Aksiyon ve heyecan',[0,3,7]],['s','Sakin ve rahat',[16,14,15]],['k','Korku ve gerilim',[8]],['b','Kafa yoran',[17,13,23]],['d','Keşif ve açık dünya',[6,9]],['r','Rol yapma',[2,3,5]],['z','Zorlu',[4,10,11]],['e','Arkadaşlarla',[24,25]],['y','Yarış ve spor',[21,22]]];
// Yeni konsol bir öncekinin oyunlarını da oynatır
const ONP=[['','Hepsi'],['pc','PC',1],['ps5','PS5',1<<1|1<<4],['ps4','PS4',1<<4],['xs','Xbox Series',1<<2|1<<5],['xo','Xbox One',1<<5],['s2','Switch 2',1<<3|1<<6],['s1','Switch',1<<6],['tel','Telefon',1<<30|1<<31]],ONI=[['','Fark etmez'],['1','Şu an indirimde']];
// İndirim bilgisi yalnız Steam ve Xbox mağazasında var; seçilen platforma uymayan indirim gösterilmez
const onMag=()=>({'':'sx',pc:'s',xs:'x',xo:'x'})[onS.p]||'',onFi=id=>onInd?.get(id)?.f.filter(f=>onMag().includes(f.k)).sort((a,b)=>a.u-b.u)[0];
const onGrup=(k,ad,l)=>`<h3 id="onh${k}">${ad}</h3><div class="yt" role="group" aria-labelledby="onh${k}">${l.map(([v,t])=>`<button type="button" data-onk="${k}" data-onv="${v}" aria-pressed="${k==='t'?v?onS.t.includes(v):!onS.t.length:onS[k]===v}">${t}</button>`).join('')}</div>`;
const onSor=()=>{$('ons').innerHTML=onGrup('z','Ne kadar vaktin var?',ONZ)+onGrup('t','Canın ne çekiyor?',[['','Fark etmez'],...ONT])+onGrup('p','Nerede oynayacaksın?',ONP)+(onMag()?onGrup('i','Fiyatı',ONI):'')+`<div class="sr"><button type="button" class="b ana" data-ong="1">${onL.length?'Başka oyunlar öner':'Oyun öner'}</button></div>`};
const onSec=()=>{const H=agir(),n=H.n,tad=new Float64Array(n),eh=new Int16Array(n).fill(-1),ks=Object.entries(K).map(([id,o])=>({id,n:o.n,y:o.y||[],v:o.v||[],w:agirlik(o)})).filter(k=>k.y.length&&k.w>0).sort((a,b)=>b.w-a.w).slice(0,15),eb=new Float64Array(n);
 ks.forEach((k,x)=>{const s=benz(k);for(let j=0;j<n;j++){const p=s[j]*Math.min(1.5,.6+k.w*.5);if(p>eb[j]){eb[j]=p;eh[j]=s[j]>.62?x:-1}}});for(let j=0;j<n;j++)tad[j]=eb[j];
 const kad=new Set([...Object.values(K),...Object.values(S)].map(o=>o.n&&duz(o.n))),pm=ONP.find(x=>x[0]===onS.p)?.[2]??0,ar=ONA[onS.z],ty=onS.t.map(t=>ONT.find(x=>x[0]===t)?.[2]||[]),ad=[];
 for(let j=0;j<n;j++){const i=H.I[j];if(i<0||Depo.cikmadi(i)||pm&&!(Depo.pl(i)&pm))continue;const gm=Depo.gm(i),uy=ty.reduce((t,l)=>t+l.some(y=>gm>>>y&1),0);if(ty.length&&!uy)continue;const pq=Depo.pq(i);if(pq&&pq<72)continue;const g=nesne(i);if(onGor.has(g.id)||K[g.id]||S[g.id]||kad.has(duz(g.n))||onS.i&&onMag()&&!onFi(g.id))continue;
  let c=0;if(ar){const s=sure(g);if(!s)continue;if(s.son){if(onS.z!=='d')continue}else{if(!(s.a>=ar[0]&&s.a<ar[1]))continue;if(s.t)c-=.5}}
  ad.push({g,j,c:c+uy/(ty.length||1)*1.4+(pq?(pq-80)/22:-.1)+Math.max(0,1.3-i/3500)+tad[j]*1.6+Math.random()*1.1})}
 ad.sort((a,b)=>b.c-a.c);const sec=[];
 // Aynı seriden ya da birbirinin kopyası üç öneri çıkmasın
 for(const x of ad){if(sec.length>2)break;const ek=g=>duz(g.n).slice(0,8),b=ek(x.g);if(sec.some(y=>ek(y.g).startsWith(b)||b.startsWith(ek(y.g))||x.g.y.length>1&&String(y.g.y)===String(x.g.y)&&ad.length>20))continue;sec.push(x)}
 return{top:ad.length,l:sec.map(x=>({id:x.g.id,en:eh[x.j]>=0?ks[eh[x.j]].n:''}))}};
const onKart=({id,en})=>{const g=bul(id);if(!g)return'';const c=renkK(g),f=onFi(id),o=S[id];return`<article class="onk"${c?` style="--c:${c}"`:''}><button type="button" class="onb" data-ono="${esc(id)}" aria-label="${esc(g.n)}">${box(g)}</button><div><h3>${esc(g.n)}</h3><p class="m">${[g.k<'9'?g.k.slice(0,4):'',...(g.y||[]).slice(0,3).map(i=>TUR[i])].filter(Boolean).join(', ')}</p><ul>${sureYazi(g)?`<li>${sureYazi(g)}</li>`:''}${g.pc?`<li>${FYEN?g.pc+'%':'%'+g.pc} olumlu Steam yorumu</li>`:''}${en?`<li>Sevdiğin ${esc(en)} oyununa benziyor</li>`:''}${f?`<li>${fyPara(f.p,f.k)} (${f.k==='x'?'Xbox':'Steam'} indirimi)</li>`:''}</ul><div class="sr"><button type="button" class="b" data-ono="${esc(id)}">Oyuna bak</button><button type="button" class="b" data-onf="${esc(id)}" aria-pressed="${!!o}">${o?'Takiptesin':'Takip et'}</button></div></div></article>`};
const onCiz=()=>{$('onr').innerHTML=onL.length?`<div class="ong">${onL.map(onKart).join('')}</div>`:'';for(const c of $('onr').querySelectorAll('canvas'))Kapak.ciz(c)};
const onBul=async()=>{const no=++onNo;$('onr').innerHTML='<p class="m">Oyunlar seçiliyor…</p>';try{await ilk;if(onS.i&&onMag()&&!onInd)onInd=new Map((IDL||await idYuk('indirim')).map(o=>[o.id,o]))}catch{if(no===onNo)$('onr').innerHTML='<p>İndirim listesi yüklenemedi. Biraz sonra yeniden dene ya da fiyat seçimini kaldır.</p>';return}
 await new Promise(r=>setTimeout(r,30));if(no!==onNo)return;let r=onSec();if(!r.l.length&&onGor.size){onGor.clear();r=onSec()}onL=r.l;for(const x of onL)onGor.add(x.id);onSor();onCiz();if(!onL.length){$('onr').innerHTML='<p>Bu seçimlere uyan oyun bulamadım. Birini “Fark etmez” yapıp yeniden dene.</p>';return}$('onr').scrollIntoView({block:'start',behavior:matchMedia('(prefers-reduced-motion:reduce)').matches?'auto':'smooth'})};
const onAc=()=>{if($('ond').open)return;onSor();onCiz();$('ond').showModal();$('ond').scrollTop=0};
$('onx').onclick=()=>$('ond').close();
$('ond').addEventListener('click',e=>{if(e.target===$('ond'))return $('ond').close();const b=e.target.closest('button');if(!b)return;const d=b.dataset;
 if(d.onk){const v=d.onv;if(d.onk==='t'){onS.t=!v?[]:onS.t.includes(v)?onS.t.filter(x=>x!==v):[...onS.t,v].slice(-3)}else onS[d.onk]=v;L.set('oyun.ons',onS);onGor.clear();for(const x of b.parentElement.children)x.setAttribute('aria-pressed',d.onk==='t'?x.dataset.onv?onS.t.includes(x.dataset.onv):!onS.t.length:x===b);if(d.onk==='p'){onSor();$('ons').querySelector(`[data-onk=p][data-onv="${v}"]`).focus({preventScroll:true})}}
 else if(d.ong)onBul();
 else if(d.onf){const i=d.onf,o=S[i];put(i,o?null:takipVer(i));b.setAttribute('aria-pressed',!o);b.textContent=o?'Takip et':'Takiptesin'}
 else if(d.ono){$('ond').close();detay(d.ono)}});
document.addEventListener('click',e=>{if(e.target.closest?.('[data-onac]')){e.stopPropagation();onAc()}},true);
addEventListener('popstate',()=>{if(location.hash==='#oner')onAc()});
if(/#oner$/.test(ilkAdres))ilk.then(()=>setTimeout(onAc,0));
