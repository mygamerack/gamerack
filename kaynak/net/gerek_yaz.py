# net/gerek.json -> gerek/<oyun numarası % 64>.json ve gerek/parca.json (seçim listeleri). Satır: {"620":[[işlemci,kart,bellek,alan, işlemci gücü,kart gücü,bellek GB],[önerilen]]}; güç bulunamazsa 0
import json,os,sys
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import parca as p
K=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/';Y=(K+('../' if os.path.exists(K+'../hepsi') else '../oyun-sitesi/'))+'gerek/';os.makedirs(Y,exist_ok=True)
G=json.load(open(K+'net/gerek.json'));D=[{} for _ in range(64)];say=[0,0,0]
def s(r):return[*r,round(p.cpu(r[0]) or 0),round(p.gpu(r[1]) or 0,1),p.gb(r[2]) or 0] if r and any(r) else 0
for i in sorted(G,key=int):
    m,o=(G[i][1:]+[None,None])[:2];m,o=s(m),s(o)
    if not m and not o:continue
    D[int(i)%64][i]=[m,o] if o else [m];x=m or o;say[0]+=1;say[1]+=x[4]>0;say[2]+=x[5]>0
for z,d in enumerate(D):json.dump(d,open(f'{Y}{z}.json','w'),ensure_ascii=False,separators=(',',':'))
duz=lambda g:[[k,[[a,v] for a,v in l]] for k,l in g.items()]
json.dump({'g':[['NVIDIA '+a,l] for a,l in duz(p.NV)]+[['AMD '+a,l] for a,l in duz(p.AM)]+duz(p.IN)+[['iGPU (Intel / AMD)',[[a,v] for a,v in p.TM]]],'c':p.CPU},open(Y+'parca.json','w'),ensure_ascii=False,separators=(',',':'));print('Gereksinim sayfada',say[0],'işlemcisi tanınan',say[1],'kartı tanınan',say[2])
