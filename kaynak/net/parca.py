# Parça tablosu: ekran kartı ve işlemcilerin yaklaşık oyun gücü. Sayılar kendi kabaca kıyasımızdır (GTX 1060 = 100, i5-8400 = 100); ölçüm değildir, başka sitelerden alınmaz.
import re
def t(s):return[(a.strip(),float(b)) for a,b in(x.rsplit(' ',1) for x in re.split(r'[,\n]\s*',s.strip()))]
NV={'RTX 50':t('RTX 5090 790,RTX 5080 560,RTX 5070 Ti 480,RTX 5070 390,RTX 5060 Ti 300,RTX 5060 255,RTX 5050 180'),
'RTX 40':t('RTX 4090 620,RTX 4080 Super 510,RTX 4080 500,RTX 4070 Ti Super 430,RTX 4070 Ti 400,RTX 4070 Super 375,RTX 4070 325,RTX 4060 Ti 260,RTX 4060 215,RTX 4050 160'),
'RTX 30':t('RTX 3090 Ti 415,RTX 3090 375,RTX 3080 Ti 365,RTX 3080 330,RTX 3070 Ti 275,RTX 3070 260,RTX 3060 Ti 225,RTX 3060 170,RTX 3050 Ti 130,RTX 3050 120'),
'RTX 20':t('RTX 2080 Ti 250,RTX 2080 Super 215,RTX 2080 205,RTX 2070 Super 190,RTX 2070 170,RTX 2060 Super 160,RTX 2060 145'),
'GTX 16':t('GTX 1660 Ti 125,GTX 1660 Super 123,GTX 1660 110,GTX 1650 Super 98,GTX 1650 Ti 84,GTX 1650 75,GTX 1630 48'),
'GTX 10':t('GTX 1080 Ti 205,GTX 1080 160,GTX 1070 Ti 148,GTX 1070 132,GTX 1060 100,GTX 1050 Ti 62,GTX 1050 50,GT 1030 24'),
'GTX 900':t('GTX 980 Ti 128,GTX 980 108,GTX 970 92,GTX 960 60,GTX 950 50'),
'GTX 700':t('GTX 780 Ti 90,GTX 780 75,GTX 770 62,GTX 760 50,GTX 750 Ti 40,GTX 750 33,GT 740 18,GT 730 12,GT 710 5'),
'GTX 600':t('GTX 690 95,GTX 680 58,GTX 670 52,GTX 660 Ti 46,GTX 660 40,GTX 650 Ti 32,GTX 650 23,GT 640 12,GT 630 8,GT 620 5,GT 610 3'),
'GTX 500 / 400':t('GTX 590 65,GTX 580 42,GTX 570 37,GTX 560 Ti 32,GTX 560 28,GTX 550 Ti 19,GTX 480 37,GTX 470 31,GTX 465 27,GTX 460 24,GTS 450 16,GT 440 10,GT 430 7'),
'MX':t('MX450 40,MX350 30,MX330 24,MX250 22,MX150 21,MX130 14,MX110 11')}
ES=t('GTX 295 30,GTX 285 22,GTX 280 20,GTX 275 20,GTX 260 17,GTS 250 11,GT 240 6,GT 220 4,GeForce 9800 11,GeForce 9600 8,GeForce 9500 4,GeForce 9400 2,GeForce 8800 10,GeForce 8600 4,GeForce 8500 2,GeForce 8400 1,GeForce 7950 6,GeForce 7900 5,GeForce 7800 4,GeForce 7600 2,GeForce 7300 1,GeForce 6800 2,GeForce 6600 1,GeForce 6200 0.5,GT 540 7,GT 520 3,GT 330 4,GTX 970M 62,GTX 960M 38,GTX 950M 32,940M 12,Titan X 125,GTX 600 series 23,GTX 700 series 33,HD 7000 series 15,HD 5000 series 9')
AM={'RX 9000':t('RX 9070 XT 490,RX 9070 430,RX 9060 XT 290,RX 9060 250'),
'RX 7000':t('RX 7900 XTX 520,RX 7900 XT 440,RX 7900 GRE 370,RX 7800 XT 335,RX 7700 XT 285,RX 7600 XT 225,RX 7600 210'),
'RX 6000':t('RX 6950 XT 365,RX 6900 XT 345,RX 6800 XT 325,RX 6800 285,RX 6750 XT 245,RX 6700 XT 230,RX 6700 205,RX 6650 XT 190,RX 6600 XT 180,RX 6600 155,RX 6500 XT 82,RX 6400 62'),
'RX 5000':t('RX 5700 XT 175,RX 5700 155,RX 5600 XT 140,RX 5500 XT 95'),
'Vega / RX 500 / RX 400':t('Radeon VII 180,RX Vega 64 150,RX Vega 56 135,RX 590 105,RX 580 98,RX 570 85,RX 560 45,RX 550 25,RX 480 93,RX 470 80,RX 460 40'),
'R9 / R7':t('R9 Fury X 120,R9 Fury 110,R9 390X 100,R9 390 95,R9 380X 68,R9 380 62,R9 290X 95,R9 290 88,R9 285 58,R9 280X 62,R9 280 55,R9 270X 47,R9 270 42,R7 370 42,R7 360 30,R7 265 38,R7 260X 32,R7 260 28,R7 250X 20,R7 250 12,R7 240 8'),
'HD 7000':t('HD 7970 58,HD 7950 50,HD 7870 45,HD 7850 38,HD 7790 30,HD 7770 22,HD 7750 15')}
ES+=t('HD 6990 55,HD 6970 37,HD 6950 33,HD 6870 28,HD 6850 24,HD 6790 20,HD 6770 17,HD 6750 14,HD 6670 10,HD 6570 7,HD 6450 3,HD 5870 28,HD 5850 24,HD 5830 18,HD 5770 16,HD 5750 13,HD 5670 9,HD 5570 6,HD 5450 2,HD 4890 16,HD 4870 15,HD 4850 12,HD 4830 10,HD 4770 11,HD 4670 6,HD 4650 4,HD 3870 7,HD 3850 6,HD 3650 3,HD 2900 7,HD 2600 3,X1950 6,X1900 5,X1800 4,X1600 2')
IN={'Intel Arc':t('Arc B580 235,Arc B570 205,Arc A770 185,Arc A750 170,Arc A580 150,Arc A380 60,Arc A310 42')}
TM=t('Radeon 890M 72,Radeon 780M 60,Radeon 760M 48,Radeon 680M 45,Radeon 660M 30,Radeon Vega 11 20,Radeon Vega 8 17,Intel Iris Xe 28,Intel UHD Graphics 13,Intel HD Graphics 630 11,Intel HD Graphics 530 10,Intel HD Graphics 4600 7,Intel HD Graphics 4000 4.5,Intel HD Graphics 3000 2')
GPU=[x for g in(NV,AM,IN) for l in g.values() for x in l]+ES+TM
n=lambda s:re.sub(r'[^a-z0-9]','',s.lower())
def gpu(s):
    """Yazıdaki kartların en zayıfı yeter: "GTX 1060 / RX 580" iki seçenektir"""
    ham=s
    s=re.sub(r'(?i)geforce|nvidia|radeon(?! vii)|\bati\b|\bamd\b|\b\d+\s*(?:gb|mb)\b',' ',s);s=re.sub(r'(?i)(\d{3,4})\s*-?\s*(ti|super|xtx|xt|gre|x|m)\b',r'\1 \2',s);b=[]
    for p in re.split(r'[/,;|]| or | and | veya ',s):
        q=re.sub(r'[^a-z0-9 ]',' ',p.lower());q=re.sub(r'\b(rtx|gtx|gts|gt|rx|hd|r9|r7|mx)\s*(?=\d)',r'\1 ',q);q=' '+' '.join(q.split())+' ';iy=None
        for ad,v in GPU:
            a=re.sub(r'(?i)geforce |radeon (?!vii)','',ad).lower();a=re.sub(r'(\d)(x)$',r'\1 \2',a);m=re.search(r'\d{3,4}|\bvii\b|vega \d+|iris xe|uhd',a)
            if f' {a} ' in q and(iy is None or len(a)>iy[0]):iy=(len(a),v)
            elif m and re.search(rf'(?<![\d.])(?<!hd ){re.escape(m[0])}(?![\d.])',q) and re.fullmatch(r'(?:rtx|gtx|rx|gts|gt) \d{3,4}',a) and iy is None and f' {m[0]} ' in q and b:iy=(0,v) # "GTX 1060 / 970" gibi kısa yazım
        if iy:b.append(iy[1])
    if not b: # yalnız marka ve sayı ("NVIDIA 970", "8800GT", "AMD 5570")
        for m in re.finditer(r'(?:nvidia|geforce|gtx|rtx|\bgt|amd|\bati|radeon|\bhd|\brx|\br9|\br7)\W{0,3}(\d{3,4})(?= ?(?:gts?|gtx?|xt|pro|hd)?\b)(?! ?(?:mb|gb|series))',ham,re.I):
            if m[1] in YAL:b.append(YAL[m[1]])
    if not b: # kart adı yok: yalnız sürüm ya da bellek yazıyor
        h=ham.lower();v=[float(x)/(1024 if k=='mb' else 1) for x,k in re.findall(r'(\d+(?:\.\d+)?)\s*(mb|gb)',h)];dx=[int(x) for x in re.findall(r'(?:directx|dx|direct3d)\s*\W?(\d+)',h)]
        if re.search(r'integrated|onboard|on-board',h):b.append(5)
        elif v:x=max(v);b.append(next(p for l,p in((.13,1),(.26,2),(.6,5),(1.1,18),(2.1,38),(3.1,55),(4.1,70),(6.1,98),(8.1,150),(1e9,250)) if x<=l))
        elif dx:b.append({9:2,10:5,11:10,12:20}.get(max(dx),1 if max(dx)<9 else 20))
        elif re.search(r'(?:shader|pixel)|opengl',h):b.append(5 if re.search(r'opengl\s*[34]|(?:model|shader)\s*[45]',h) else 2)
        elif re.fullmatch(r'\W*any\W*',h):b.append(1)
    return min(b) if b else None
YAL={}
for _a,_v in GPU:
    _m=re.fullmatch(r'(?:RTX|GTX|GT|RX|R9|HD|GeForce) (\d{3,4})',_a)
    if _m:YAL.setdefault(_m[1],_v)
INT={1:(28,38,48),2:(36,50,60),3:(40,54,65),4:(45,60,72),5:(47,63,76),6:(50,66,82),7:(53,70,88,120),8:(72,100,118,126),9:(76,106,128,145),10:(84,118,142,155),11:(92,132,150,158),12:(112,158,182,198),13:(120,180,212,228),14:(124,186,220,232)}
RYZ={1:(60,88,102),2:(66,98,112),3:(84,122,138,150),4:(80,118,132,138),5:(102,152,172,185),6:(108,150,162,170),7:(110,182,205,225),8:(120,170,182),9:(130,196,220,236)}
def cpu(s):
    s=' '+re.sub(r'(?i)\b(?:intel|amd|core(?!\s*2)|cpu|processor)\b|[™®©]',' ',s).lower()+' ';b=[]
    for m in re.finditer(r'(?<![a-z0-9])i\s*-?\s*([3579])(?:\s*-?\s*(\d{3,5})([a-z]{0,2}))?(?![a-z0-9])',s):
        k=(3,5,7,9).index(int(m[1]));no=m[2] or'';ge=1 if len(no)==3 else int(no[0]) if len(no)==4 and no[0]!='1' else int(no[:2]) if len(no)>=4 else 0
        t_=INT.get(ge) or(INT[2] if not no else None)
        if t_ and k<len(t_):b.append(t_[k]*(.7 if 'u' in(m[3] or'') else 1))
    for m in re.finditer(r'ryzen\s*-?\s*([3579])?\s*-?\s*(\d)?\d{0,3}',s):
        k=(3,5,7,9).index(int(m[1])) if m[1] else 1;t_=RYZ.get(int(m[2]) if m[2] else 1)
        if t_:b.append(t_[min(k,len(t_)-1)])
    for p,v in((r'core\s*2\s*quad|\bq[689]\d{3}\b',24),(r'core\s*2\s*(?:duo)?|\be[4-8]\d{3}\b',14),(r'\bultra 5',190),(r'\bultra 7',215),(r'\bultra 9',230),(r'pentium\s*(?:4|iv)',5),(r'pentium\s*d',6),(r'pentium',20),(r'celeron',12),(r'fx\s*-?\s*[89]\d{3}',52),(r'fx\s*-?\s*6\d{3}',42),(r'fx\s*-?\s*4\d{3}',34),(r'phenom\s*(?:ii|2)?\s*x6',36),(r'phenom\s*(?:ii|2)',30),(r'phenom',22),(r'athlon\s*(?:64)?\s*x2',10),(r'athlon\s*(?:ii|2|x4)',24),(r'\ba10\b',28),(r'\ba8\b',24),(r'\ba6\b',16)):
        if re.search(p,s):b.append(v);break
    if not b:
        if re.search(r'^\W*any\W*$',s):b.append(5)
        elif re.search(r'quad|4[- ]?(?:core|çekirdek)|four core',s):b.append(30)
        elif re.search(r'dual|2[- ]?core|two core',s):b.append(14)
        elif re.search(r'\d(?:\.\d)?\+?\s*ghz',s):b.append(10)
    return min(b) if b else None
def gb(s):
    m=re.search(r'(\d+(?:[.,]\d+)?)\s*(gb|gib|mb|tb)',s,re.I)
    if not m:return None
    v=float(m[1].replace(',','.'));k=m[2].lower();return round(v/1024 if k=='mb' else v*1024 if k=='tb' else v,2)
CPU=[['Intel Core Ultra',[[f'Core Ultra {a}',v] for a,v in((5,190),(7,215),(9,230))]]]+[[f'Intel Core i {g if g>1 else ""}xxx',[[f'Core i{(3,5,7,9)[k]}-{g if g>1 else ""}{"xxx"}',v] for k,v in enumerate(INT[g])]] for g in sorted(INT,reverse=True)]+[[f'AMD Ryzen {g}000',[[f'Ryzen {(3,5,7,9)[k]} {g}xxx',v] for k,v in enumerate(RYZ[g])]] for g in sorted(RYZ,reverse=True)]+[['AMD FX / Phenom, Intel Pentium / Core 2',[['AMD FX-8000 / 9000',52],['AMD FX-6000',42],['AMD FX-4000',34],['AMD Phenom II',30],['Intel Pentium G',30],['Intel Core 2 Quad',24],['Intel Core 2 Duo',14],['Intel Celeron',12]]]]
if __name__=='__main__':
    for s in('NVIDIA GeForce GTX 1060 6GB or AMD Radeon RX 580 8GB','GTX 970 / RX 480','Nvidia GTX 1650 4GB / AMD RX 5500XT 4GB / Intel ARC A380 6GB','NVIDIA GeForce 8600/9600GT, ATI/AMD Radeon HD2600/3600','GeForce GTX 1070 8 GB or AMD RADEON RX VEGA 56 8 GB','Intel HD Graphics 4000','Any DirectX 11 card','NVIDIA RTX2060 SUPER','Radeon R9 280X','GTX 660Ti','Intel UHD 630'):print(s,'->',gpu(s))
    for s in('Intel Core i5 750 or higher','AMD Ryzen 3 3100 / Intel i3-8100','INTEL CORE I7-8700K or AMD RYZEN 5 3600X','Dual core from Intel or AMD at 2.8 GHz','Core i5-12400F','Intel Core i7','Intel Core2 Duo E6600','2.0 Ghz','Ryzen 7 7800X3D','i3-10100','Intel Core Ultra 7 265K'):print(s,'->',cpu(s))
