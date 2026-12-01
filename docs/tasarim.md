# Combat Arena — Notlar

## KT1 sonrası düzeltmeler (görsel, performans, his)
- Fare çalışmıyordu: ekran ortasındaki nişangâh parçaları fare olaylarını yutuyordu. Arayüzün hepsi MOUSE_FILTER_IGNORE; fare `Player._input`'ta okunuyor.
- Titreyen dokular: üst üste binen halka kutularının aynı düzlemdeki yüzleri (z-fighting), tünel duvarı tepeleriyle zemin, mermi delikleri. Halkalar artık kenarları ortak dilimlerden (prizma) kurulu; uzakta kıpırdama için anizotropik mip.
- Performans: bütün arena malzeme başına tek mesh (yüzlerce çizim çağrısı yerine birkaç), çarpışma tek gövdede; meşale ışıkları gölgesiz; SSAO yarım çözünürlük; efekt malzemeleri paylaşılıyor.
- Sınır: 42 m'lik tuğla duvar kalktı; yürüme yolunda korkuluk, ötesi gökyüzü (assets/shaders/sky.gdshader: gün batımı, güneş, bulutlar, uzak tepeler). Dışarı çıkışı görünmez bir çarpışma halkası ve düşme sonrası yeniden doğma engeller.
- Görsellik: tribün kornişleri, kemerlerde kızıl sancaklar, meşale kıvılcımları, havada kum tozu, güneş saçılımı.
- Vuruş hissi: isabette duraksama (kafa 0.06 sn, yumruk 0.085 sn), kamera sarsıntısı, yumrukta görüş açısı darbesi, namlu alevi, nişangâh açılması, isabet işareti büyümesi, manken tabanından sallanır.
