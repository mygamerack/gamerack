# İndirimler sayfasının listesi: fiyat/ klasöründeki son kayıtlardan, bilinirlik sırasına göre (hepsi/0.json, ilk 8 bin oyun) süren indirimleri toplar. Ağ kullanmaz; fiyat.py ve xfiyat.py'den sonra çalışır.
# fiyat/indirim.json: {"t":zaman,"l":["e620|s|143/719|199/999|16|0"]}: oyun, s Steam / x Xbox, Türkiye ve ABD fiyatı/aslı (indirim yoksa boş), son gün, başladığı gün (1 Ocak 2027'den beri). indirimon.json ana sayfa için ilk 150 satırdır
import json,os,sys,time
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));from fiyat import F,gunu
bugun=gunu(time.time());D={f[:-5]:json.load(open(F+f)) for f in os.listdir(F) if f[:-5].lstrip('x').isdigit()}
def satir(k,v):
    a,_,b=v.partition('|');b=int(b) if b else None
    if b is not None and b<bugun:return None
    L=[e.split(',') for e in a.split(';')];x=[q if '/' in q else '' for q in L[-1][1:3]]
    if not any(x):return None
    i=len(L)-1
    while i and '/' in L[i-1][1]+L[i-1][2]:i-=1
    return f"{k}|{x[0]}|{x[1]}|{'' if b is None else b}|{L[i][0]}"
l=[]
for o in json.load(open(F+'../hepsi/0.json')):
    i=o.split('|')[0];s=i if i.isdigit() else '';g='e'+i if s else i
    if s and (v:=D.get(str(int(s)%256),{}).get(s)) and (r:=satir('s',v)):l.append(g+'|'+r)
    if (v:=D.get('x'+str(sum(map(ord,g))%16),{}).get(g)) and (r:=satir('x',v.split(':',1)[1])):l.append(g+'|'+r)
t=json.load(open(F+'t.json'))['t']
for ad,m in(('indirim',l),('indirimon',l[:150])):json.dump({'t':t,'l':m},open(F+ad+'.json','w'),separators=(',',':'))
print('İndirimde',len(l),'satır')
