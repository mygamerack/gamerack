// ---- Bildirimler: takip edilen oyunların indirimleri (fiyat/ klasöründen) ve forum yanıtları. Takip listesi kimseye gönderilmez, karşılaştırma tarayıcıda yapılır
// IN: t fiyatların zamanı, d dil, k ilk bakış bitti mi, c oyun → süren indirimler, g indirim → 1 haber verildi, 2 görüldü
const zlp=$('zlp'),inYeni=new Set;let IN=L.get('oyun.ind',null),inIs=0,inAn=0;if(!IN||typeof IN!=='object'||!IN.c||!IN.g)IN={t:0,k:0,c:{},g:{}};
function inBak(){clearTimeout(inBak.z);inBak.z=setTimeout(inTara,700)}
const inGun=()=>Math.floor((Date.now()/1e3+10800-Date.UTC(2027,0,1)/1e3)/86400);
const inYer=id=>{const s=/^[es]\d+$/.test(id)?id.slice(1):'';return[...(s?[['s',String(s%256),s]]:[]),['x','x'+[...id].reduce((t,c)=>t+c.charCodeAt(0),0)%16,id]]};
// Süren indirim: son kayıt indirimliyse, indirimin başladığı gün ve biliniyorsa son günü
const inSur=(k,v)=>{const m=k==='x'?/^[A-Z0-9]{12}:(.+)$/.exec(v)?.[1]:v;if(!m)return null;const{l,b}=fyCoz(m),x=l.at(-1);if(!x||x.p===null||!(x.a>x.p))return null;let i=l.length-1;while(i&&l[i-1].p!==null&&l[i-1].a>l[i-1].p)i--;return{k,p:x.p,a:x.a,g:l[i].g,b}};
// Hedef fiyatı olan oyunda yalnız o mağazanın fiyatı hedefe inince haber verilir
const inHed=(o,k,v)=>{const h=o?.h;if(!h||h.k==='x'&&h.d!==(FYEN?'en':'tr'))return inSur(k,v);if(h.k!==k)return null;const m=k==='x'?/^[A-Z0-9]{12}:(.+)$/.exec(v)?.[1]:v;if(!m)return null;const{l,b}=fyCoz(m),x=l.at(-1),u=y=>y.p!==null&&y.p<=h.c;if(!x||!u(x))return null;let i=l.length-1;while(i&&u(l[i-1]))i--;return{k,p:x.p,a:x.a,g:l[i].g,b:x.a>x.p?b:null,h:h.c}};
const inTara=async()=>{if(inIs){inIs=2;return}inIs=1;try{const t=(await js('fiyat/t.json')).t,dil=FYEN?'en':'tr',bas=IN.t!==t||IN.d!==dil,ids=Object.keys(S),al=ids.filter(i=>bas||!IN.c[i]||(IN.h?.[i]||0)!==(S[i].h?.c||0)),D=new Map;inAn=Date.now();
  for(const id of al)for(const[k,d,a]of inYer(id))(D.get(d)||D.set(d,[]).get(d)).push([id,k,a]);const Y={},bit=new Set(al),is=[...D];
  await Promise.all([0,1,2,3,4,5].map(async()=>{for(let e;e=is.pop();){let j;try{j=await js(`fiyat/${e[0]}.json?${t}`)}catch{for(const[id]of e[1])bit.delete(id);continue}for(const[id,k,a]of e[1]){const s=Object.hasOwn(j,a)&&inHed(S[id],k,String(j[a]));if(s)(Y[id]||=[]).push(s)}}}));
  const C={};for(const id of ids){if(!S[id])continue;if(bit.has(id))C[id]=Y[id]||[];else if(IN.c[id])C[id]=IN.c[id]}
  // Takip ettiği anda zaten indirimde olan oyunu üye görmüştür; yeniden haber verilmez
  for(const id of inYeni)if(C[id])for(const s of C[id])IN.g[inAdi(id,s)]??=2;inYeni.clear();
  IN={t:bit.size===al.length?t:0,d:dil,k:1,c:C,g:IN.g,h:Object.fromEntries(ids.filter(i=>S[i]?.h).map(i=>[i,S[i].h.c]))};const l=inListe(),h=l.filter(x=>!IN.g[x.an]),var_=new Set(l.map(x=>x.an));for(const k in IN.g)if(!var_.has(k))delete IN.g[k];for(const x of h)IN.g[x.an]=1;
  L.set('oyun.ind',IN);if(h.length){const n=new Set(h.map(x=>x.id)).size;say(n===1&&h[0].h?`${S[h[0].id]?.n||bulG(h[0].id)?.n||'Oyun'} hedef fiyatına indi.`:n===1?`Takip ettiğin ${S[h[0].id]?.n||bulG(h[0].id)?.n||'oyun'} indirimde.`:`Takip ettiğin ${n} oyun indirimde.`)}inRoz();if(!zlp.hidden)zlCiz()}catch{}const r=inIs===2;inIs=0;if(r)inBak()};
const inAdi=(id,s)=>`${id}|${s.k}|${s.g}${s.h?'|'+s.h:''}`;
const inListe=()=>{const b=inGun();return Object.entries(IN.c).filter(([i])=>S[i]).flatMap(([id,l])=>l.filter(s=>s.b===null||s.b>=b).map(s=>({...s,id,an:inAdi(id,s)}))).sort((x,y)=>(IN.g[x.an]===2)-(IN.g[y.an]===2)||x.p/x.a-y.p/y.a)};
const inRoz=()=>{const n=inListe().filter(x=>IN.g[x.an]!==2).length+BIL.filter(x=>x.yeni).length+IZL.filter(x=>x.yeni).length,z=$('zl'),s=z.querySelector('em'),e=s.textContent;s.hidden=!n;s.textContent=n>99?'99+':n||'';z.setAttribute('aria-label',n?`Bildirimler, ${n} yeni`:'Bildirimler');if(n&&+e!==n&&!stop&&!matchMedia('(prefers-reduced-motion:reduce)').matches)z.querySelector('svg').animate([0,16,-13,9,-5,0].map(a=>({transform:`rotate(${a}deg)`})),{duration:900,easing:'ease-out'})};
const zlOyun=x=>{const g=bulG(x.id),n=g?.n||S[x.id]?.n||'Oyun';return`<button type="button" class="zls${IN.g[x.an]===2?'':' yeni'}" data-zo="${esc(x.id)}"><span class="zlk">${g?box(g):''}</span><span><b>${esc(n)}</b><span class="zlf"><i>${x.h?'Hedef fiyatında':`%${Math.round(100-x.p/x.a*100)} indirim`}</i>${fyPara(x.p,x.k)}${x.a>x.p?` <s>${fyPara(x.a,x.k)}</s>`:''}</span><small>${x.k==='x'?'Xbox mağazası':'Steam'}${x.b!==null?`, son gün ${fmt(fyGun(x.b))}`:''}</small></span></button>`};
const zlCiz=()=>{const l=inListe(),n=Object.keys(S).length,f=BIL.slice(0,5);
 zlp.innerHTML=`<h2>Bildirimler</h2><h3>Takip ettiğin oyunlarda indirim</h3>${l.length?l.slice(0,60).map(zlOyun).join(''):`<p class="m">${n?'Takip ettiğin oyunlarda şu an indirim yok. Biri indirime girince burada göreceksin.':'Henüz bir oyun takip etmiyorsun. Oyunlardaki “Takip et” düğmesine bas, indirime girince burada göresin.'}</p>`}
${BEN&&MYD===true?`<h3>Forumdan yanıtlar</h3>${f.length?f.map(x=>`<button type="button" class="zls zlb${x.yeni?' yeni':''}" data-zk="${x.konu}" data-s="${x.sira}" data-y="${x.id}">${av(x.ad,'',x.uye)}<span><b>${esc(x.ad)} ${x.alintiladi?'seni alıntıladı':'konuna yanıt yazdı'}</b><small>${esc(x.baslik)}, ${yonZ(x.t,1)}</small></span></button>`).join('')+'<button type="button" class="b" data-zh="1">Bütün yanıtlar</button>':'<p class="m">Konularına yanıt gelince burada göreceksin.</p>'}`:''}${IZL.length?`<h3>Yeni takipçilerin</h3>${IZL.slice(0,5).map(x=>`<button type="button" class="zls zlb${x.yeni?' yeni':''}" data-zu="${esc(x.ad)}">${av(x.ad,'',x.id)}<span><b>${esc(x.ad)} seni takip etti</b><small>${yonZ(x.t,1)}</small></span></button>`).join('')}`:''}`;
 for(const c of zlp.querySelectorAll('canvas'))Kapak.ciz(c);ekBas()};
const zlYer=()=>{const r=$('zl').getBoundingClientRect(),w=zlp.offsetWidth;zlp.style.left=Math.max(10,Math.min(innerWidth-w-10,r.right-w))+'px';zlp.style.top=r.bottom+12+'px';zlp.style.maxHeight=innerHeight-r.bottom-26+'px'};
const zlKapat=()=>{if(zlp.hidden)return;zlp.hidden=true;zlp.innerHTML='';$('zl').setAttribute('aria-expanded',false)};
const zlAc=()=>{krKapat();zlp.hidden=false;$('zl').setAttribute('aria-expanded',true);zlCiz();zlYer();zlp.scrollTop=0;if(!stop&&!matchMedia('(prefers-reduced-motion:reduce)').matches)zlp.animate([{opacity:0,transform:'translateY(-10px) scale(.97)'},{opacity:1,transform:'none'}],{duration:280,easing:'cubic-bezier(.2,.9,.25,1)'});
 // Açılınca hepsi görülmüş sayılır; yeniler panel açık kaldıkça işaretli durur
 for(const x of inListe())IN.g[x.an]=2;L.set('oyun.ind',IN);if(BIL.some(x=>x.yeni)){iyi(sb.rpc('forum_gordum')).catch(()=>{});BIL=BIL.map(x=>({...x,yeni:false}));bilIs();tpYaz()}if(IZL.some(x=>x.yeni)){iyi(sb.rpc('izle_gordum')).catch(()=>{});IZL=IZL.map(x=>({...x,yeni:false}))}inRoz();if(Date.now()-inAn>6e5)inBak()};
$('zl').onclick=()=>zlp.hidden?zlAc():zlKapat();
zlp.addEventListener('click',async e=>{const b=e.target.closest('button'),d=b?.dataset;if(!d)return;e.stopPropagation();if(d.zo){if(!bulG(d.zo)){mesgul(b,true);await hepsini();mesgul(b,false)}const g=bulG(d.zo),k=b.querySelector('.box');if(g){detay(d.zo,k);zlKapat()}else say('Bu oyun arşivde bulunamadı.')}else{zlKapat();if(d.zk)konuAc(+d.zk,1,+d.s,+d.y);else if(d.zu)uyeGit(d.zu);else if(d.zh)tpGit('bil')}});
document.addEventListener('pointerdown',e=>{if(!zlp.contains(e.target)&&!$('zl').contains(e.target))zlKapat()},true);
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&!zlp.hidden){e.stopPropagation();zlKapat();$('zl').focus()}},true);
addEventListener('popstate',zlKapat);addEventListener('resize',()=>zlp.hidden||zlYer());
setInterval(()=>{if(!document.hidden&&Date.now()-inAn>18e5)inBak()},6e4);document.addEventListener('visibilitychange',()=>{if(!document.hidden&&Date.now()-inAn>18e5)inBak()});
// Telefonda arama kutusu küçülüp büyüyünce cam zemini de yerine oturur
new ResizeObserver(()=>{Kabuk1.olc();Kabuk1.uyan()}).observe($('ara'));
inRoz();inBak();
