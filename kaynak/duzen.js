// Ana sayfadaki süzgeç: türler kapalıyken tek satırdır, öteki seçenekler düğmeyle açılır. Seçili olanlar kapalıyken de görünür ve tek tek kaldırılır
var szAcik=false;const szK=['p','y','d','t'];
function szYaz(){const s=$('z-s');if(s.parentNode.id!=='szr')$('szr').append(s);const l=szK.filter(k=>af[k]),n=l.length+tf.length,e=$('szn');e.hidden=!n;e.textContent=n;$('szd').classList.toggle('dolu',!!n);
 const a=$('sza');a.hidden=!n||szAcik&&!l.length&&!tf.length;const h=n?l.map(k=>`<button type="button" data-szx="${k}" aria-label="${esc($('z-'+k).selectedOptions[0].text)}, kaldır">${esc($('z-'+k).selectedOptions[0].text)}<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 7l10 10M17 7 7 17"/></svg></button>`).join('')+'<button type="button" class="szt" data-szx="*">Süzgeçleri temizle</button>':'';if(a.dataset.h!==h){a.dataset.h=h;a.innerHTML=h}}
function szAc(v){const l=$('l0'),y0=l.offsetTop;szAcik=v;$('s0').classList.toggle('szacik',v);$('szd').setAttribute('aria-expanded',v);if(!v)$('tur0').scrollLeft=$('tur0').scrollTop=0;if(krDur())return;
 // Liste yerine kayarak oturur; her karede sayfa yeniden dizilmez
 const k=y0-l.offsetTop,o={duration:620,easing:'cubic-bezier(.22,1.25,.36,1)'};for(const e of[$('sza'),$('yuk'),l])e.animate([{transform:`translateY(${k}px)`},{transform:'none'}],o);
 if(v)[...$('tur0').children,...$('sz').children].filter(e=>e.offsetTop>$('tur0').offsetTop+20||e.parentNode.id==='sz').forEach((e,i)=>e.animate([{opacity:0,transform:'translateY(-14px) scale(.94)'},{opacity:1,transform:'none'}],{duration:480,delay:Math.min(i*14,300),easing:'cubic-bezier(.22,1.25,.36,1)',fill:'backwards'}))}
$('szd').onclick=()=>szAc(!szAcik);
// Klavyeyle görünmeyen bir türe gelinirse hepsi açılır
$('tur0').addEventListener('focusin',e=>{if(!szAcik&&innerWidth>600&&e.target.offsetTop>$('tur0').offsetTop+20)szAc(true)});
$('sza').onclick=e=>{const k=e.target.closest('button')?.dataset.szx;if(!k)return;e.stopPropagation();if(k==='*'){tf=[];for(const x of szK)delete af[x];L.set('oyun.tf',tf)}else delete af[k];L.set('oyun.af',af);suzul();$('szd').focus({preventScroll:true})};
