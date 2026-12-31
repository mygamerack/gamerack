# Veri dosyaları değişince sayfaların içindeki sürüm numaralarını ve güvenlik kuralındaki betik özetlerini yeniler; açık sayfalar da böylece tazelenir
import re,os,hashlib,base64,glob
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../');oz=lambda L:hashlib.sha256(b''.join(open(f,'rb').read() for f in L)).hexdigest()[:10]
D=oz([O+'games.json',O+'uyelik.json']+sorted(glob.glob(O+'hepsi/*')+glob.glob(O+'profil/*')));A=oz([O+'img/b/adres.json']);SV=oz(sorted(glob.glob(O+'sahne/*.json')))
eski=open(O+'surum.txt').read().strip();assert re.fullmatch(r'[0-9a-f]{10}',eski)
V=hashlib.sha256((eski+D+A+SV).encode()).hexdigest()[:10];Y={}
for f in('index.html','en.html'):
    h=open(O+f).read();h,a=re.subn(r"(D=')[0-9a-f]{10}(')",rf'\g<1>{D}\2',h);h,b=re.subn(r'(img/b/adres\.json\?v=)[0-9a-f]{10}',rf'\g<1>{A}',h);h,c=re.subn(r'(sahne/\$\{k\}\.json\?v=)[0-9a-f]{10}',rf'\g<1>{SV}',h)
    assert (a,b,c)==(1,1,1) and eski in h,(f,a,b,c);h=h.replace(eski,V)
    o=' '.join("'sha256-"+base64.b64encode(hashlib.sha256(x.encode()).digest()).decode()+"'" for x in re.findall(r'<script>(.*?)</script>',h,re.S))
    h,n=re.subn(r"(script-src 'self')(?: 'sha256-[^']+')+",lambda m:m[1]+' '+o,h);assert n==1,(f,n);Y[f]=h
for f,h in Y.items():open(O+f,'w').write(h)
open(O+'surum.txt','w').write(V);print('sürüm',eski,'→',V)
