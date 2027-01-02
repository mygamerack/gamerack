// Arka plan görselini ana iş parçacığının dışında kırpar ve küçültür: sayfa geçişindeki animasyon beklemez
onmessage=async e=>{const{n,f,a}=e.data;try{const b=await createImageBitmap(f,...a);f.close();postMessage({n,b},[b])}catch{f.close();postMessage({n})}};
