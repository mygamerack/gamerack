# Steam'deki bütün oyunlar (anahtar istemez). Çıktı: verilen dosyaya satır satır JSON (kimlik sırasıyla) + popüler sıralar
import json,subprocess,time,re,sys
from concurrent.futures import ThreadPoolExecutor as T
def sor(servis,q):
    for n in range(7):
        r=subprocess.run(['curl','-s','--compressed','-m','60','-G',f'https://api.steampowered.com/{servis}/v1/','--data-urlencode','input_json='+json.dumps(q)],capture_output=True).stdout
        try:
            d=json.loads(r)['response']
            if d.get('store_items') is not None or 'metadata' in d:return d
        except Exception:pass
        time.sleep(4*(n+1))
    raise SystemExit('Steam yanıt vermedi: '+json.dumps(q)[:200])
BAG={"language":"english","country_code":"US"}
VERI={"include_release":True,"include_reviews":True,"include_basic_info":True,"include_assets":True,"include_screenshots":True,"include_tag_count":20,"include_platforms":True}
def sorgu(bas,say,sira,veri,**f):return sor('IStoreQueryService/Query',{"query":{"start":bas,"count":say,"sort":sira,"filters":{"type_filters":{"include_games":True},**f}},"context":BAG,"data_request":veri})
def oz(x):
    a=x.get('assets')or{};s=(x.get('screenshots')or{}).get('all_ages_screenshots')or[];r=x.get('release')or{};b=x.get('basic_info')or{};v=(x.get('reviews')or{}).get('summary_filtered')or{}
    return dict(i=x['appid'],n=x.get('name',''),t=[t['tagid'] for t in sorted(x.get('tags')or[],key=lambda t:-t.get('weight',0))],ds=x.get('content_descriptorids')or[],r=v.get('review_count',0),pc=v.get('percent_positive',0),
     d=r.get('steam_release_date',0),o=r.get('original_release_date',0),cs=int(bool(r.get('is_coming_soon'))),cd=r.get('coming_soon_display',''),ea=int(bool(r.get('is_early_access'))),
     gl=[c['name'] for c in b.get('developers')or[]][:2],yy=[c['name'] for c in b.get('publishers')or[]][:2],
     g=[a.get('library_hero',''),a.get('library_hero_2x',''),[re.sub(r'^steam/apps/\d+/|\?.*','',q['filename']) for q in s[:1]]],h=a.get('header',''),h2=a.get('header_2x',''))
if __name__=='__main__':
    t0=time.time();n=sorgu(0,1,2,{})['metadata']['total_matching_records'];S={}
    with T(4) as t:
        for d in t.map(lambda s:sorgu(s,1000,2,VERI),range(0,n,1000)):
            for x in d.get('store_items')or[]:
                if x.get('success')==1 and x.get('visible') and 'appid' in x:S[x['appid']]=oz(x)
        liste=lambda sira,say,**f:[y['appid'] for d in t.map(lambda s:sorgu(s,500,sira,{},**f),range(0,say,500)) for y in d.get('ids')or[]]
        P={'pop':liste(10,1000),'bekle':liste(10,8000,coming_soon_only=True)}
    assert len(S)>n*.9,(len(S),n)
    with open(sys.argv[1],'w') as f:
        f.write(json.dumps(P)+'\n')
        for i in sorted(S):f.write(json.dumps(S[i],ensure_ascii=False,separators=(',',':'))+'\n')
    print('Steam',len(S),'/',n,round(time.time()-t0),'sn')
