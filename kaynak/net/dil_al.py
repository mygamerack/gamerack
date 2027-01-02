# Türkçe desteği: Steam'in kendi dil bilgisinden (anahtar istemez). Çıktı hepsi/dil.json: {"t":gün,"n":bakılan oyun,"s":seslendirme,"a":altyazı,"m":yalnız menüler}; her biri artan oyun numaralarının 36'lık farkları
import json,os,sys,datetime
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import steam_al as s
from concurrent.futures import ThreadPoolExecutor as T
K=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/';Y=(K+('../' if os.path.exists(K+'../hepsi') else '../oyun-sitesi/'))+'hepsi/dil.json';TR=21
def b36(n):
    r=''
    while True:
        n,k=divmod(n,36);r='0123456789abcdefghijklmnopqrstuvwxyz'[k]+r
        if not n:return r
if __name__=='__main__':
    n=s.sorgu(0,1,2,{})['metadata']['total_matching_records'];C={'s':set(),'a':set(),'m':set()};bak=set()
    with T(4) as t:
        for d in t.map(lambda b:s.sorgu(b,1000,2,{"include_supported_languages":True}),range(0,n,1000)):
            for x in d.get('store_items')or[]:
                if x.get('success')!=1 or 'appid' not in x:continue
                bak.add(x['appid']);l=next((l for l in x.get('supported_languages')or[] if l.get('elanguage')==TR and l.get('supported')),None)
                if l:C['s' if l.get('full_audio') else 'a' if l.get('subtitles') else 'm'].add(x['appid'])
    top=sum(map(len,C.values()));assert len(bak)>n*.9,(len(bak),n)
    if os.path.exists(Y):
        e=sum(len(json.load(open(Y))[k].split(',')) for k in'sam');assert top>e*.7,('Türkçe listesi beklenmedik biçimde küçüldü',e,top)
    def far(k):
        o=0;r=[]
        for i in sorted(k):r.append(b36(i-o));o=i
        return','.join(r)
    json.dump({'t':datetime.date.today().isoformat(),'n':len(bak),**{k:far(v) for k,v in C.items()}},open(Y,'w'),separators=(',',':'));print('Türkçe',{k:len(v) for k,v in C.items()},'/',len(bak))
