# Combat Arena — Notlar

## KT1 sonrası düzeltmeler (görsel, performans, his)
- Fare çalışmıyordu: ekran ortasındaki nişangâh parçaları fare olaylarını yutuyordu. Arayüzün hepsi MOUSE_FILTER_IGNORE; fare `Player._input`'ta okunuyor.
- Titreyen dokular: üst üste binen halka kutularının aynı düzlemdeki yüzleri (z-fighting), tünel duvarı tepeleriyle zemin, mermi delikleri. Halkalar artık kenarları ortak dilimlerden (prizma) kurulu; uzakta kıpırdama için anizotropik mip.
- Performans: bütün arena malzeme başına tek mesh (yüzlerce çizim çağrısı yerine birkaç), çarpışma tek gövdede; meşale ışıkları gölgesiz; SSAO yarım çözünürlük; efekt malzemeleri paylaşılıyor.
- Sınır: 42 m'lik tuğla duvar kalktı; yürüme yolunda korkuluk, ötesi gökyüzü (assets/shaders/sky.gdshader: gün batımı, güneş, bulutlar, uzak tepeler). Dışarı çıkışı görünmez bir çarpışma halkası ve düşme sonrası yeniden doğma engeller.
- Görsellik: tribün kornişleri, kemerlerde kızıl sancaklar, meşale kıvılcımları, havada kum tozu, güneş saçılımı.
- Vuruş hissi: isabette duraksama (kafa 0.06 sn, yumruk 0.085 sn), kamera sarsıntısı, yumrukta görüş açısı darbesi, namlu alevi, nişangâh açılması, isabet işareti büyümesi, manken tabanından sallanır.

## Arena yenileme ve yumruk sekmesi
- Kapaklar ve tünel kalktı: kum zemin tek parça.
- Görünmez duvar yok: en üst katta sütunlu galeri + çatı, arkasında kemer açıklıklı ve pencereli taş dış duvar (görüldüğü gibi çarpışır). Gökyüzü duvarın üstünde.
- Rampalar yerine 4 radyal merdiven: zeminden 1., 2., 3. kata kesintisiz (≈37°, gerçek basamak görüntüsü, düz eğimli çarpışma).
- Görsellik: mermer kornişler ve kaide, büyük eksen uçlarında parmaklıklı kapılar, galeri sütun başlıkları, siper sütunlarına mermer başlık/kaide.
- Duvar/sütun yumruğu: havada dik bir yüzeye (≤2.2 m) yumruk → yüzeyden 13 m/s fırlatma, en az 6.5 m/s yukarı, duvar boyunca momentum korunur; yere değmeden 2 kez (Movement.punch_bounce).
- Oturaklı his: zıplama 10 m/s, yerçekimi 32, hava ivmesi 24.

## Modeller (kullanıcının verdiği paketler)
- Revolver (CC BY 4.0) birinci şahıs tabancanın yerine geçti; FP kollar (CC BY-NC 4.0) iskeletli, kol kökleri ateş/yumruk pivotlarını izler.
- Kukla: Quaternius mankeni, bronz heykel malzemesi, dövüş duruşu, vurulunca Hit_Head / Hit_Chest.
- Model yüklenemezse eski greybox görünüm devreye girer. Dokular `tools/prepare_models.py` ile 1024 px'e küçültülür.
- Dikkat: FP kollar ticari kullanıma kapalı; Steam'de satıştan önce değiştirilmeli.
