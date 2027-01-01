# Günün bulmacası için oyun sırası. Bir kez üretilir, sonra değiştirilmez: site her gün tarihe göre sıradaki oyunu kendisi seçer.
# Yeniden üretmek gelecek günlerin cevaplarını değiştirir; yeni oyun eklemek için sonuna ekle.
import json,re,random,sys
K=sys.argv[1]
l=[x.split('|') for x in json.load(open(K+'/hepsi/0.json'))];P=[];gor=set()
yok=re.compile(r"\b(FIFA|NBA|NFL|NHL|MLB|Madden|WWE|WWF|PGA|PES|UFC|NCAA|F1|eFootball|ESPN|Backyard|NASCAR|All-Star Baseball|VR)\b|Demo\b|Bundle|Collection|Trilogy|Pack\b|Anthology|Edition|Sürüm|Remastered| / | ve |Steam|DVD|Playtest|Singstar|Karaoke|Brain Age|Wii Fit|Hannah|Barbie|Museum|Classics|Retired|gold digger|Mirror 2|Hentai|Sex|Simulator 20|\(20",re.I)
for i,x in enumerate(l[:2000]):
    if yok.search(x[1]) or not re.fullmatch(r"[\x20-\x7e’–—é®™]+",x[1]) or not re.match(r"\d{4}",x[2]) or x[2]>'20261201' or not re.match(r"[\d.]+(,|$)",x[8]):continue
    if len(x[4])<(1 if i<900 else 2) or not x[3].strip('J') or x[6][:1]=='n' and i>900 or x[6][:1]=='e' and i>1700:continue
    k=re.sub(r'\W','',x[1].lower())
    if k in gor:continue
    gor.add(k);P.append((i,('e' if x[0][0].isdigit() else '')+x[0],x[1]))
r=random.Random(20270101);r.shuffle(P)
# İlk iki ay en bilinen oyunlardan; aynı seri on gün içinde iki kez gelmez
P.sort(key=lambda p:p[0]>=260);b,kal=P[:60],P[60:];r.shuffle(kal);P=b+kal
seri=lambda p:re.sub(r'\W','',p[2].lower())[:7];S=[]
while P:
    son={seri(x) for x in S[-10:]};j=next((j for j,p in enumerate(P) if seri(p) not in son),0);S.append(P.pop(j))
json.dump([p[1] for p in S],open(K+'/bulmaca.json','w'),separators=(',',':'));print(len(S),'gün')
