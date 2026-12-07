# Combat Arena — Yol Haritası

Çalışma şekli: görevler sırayla yapılır, her biri CI'da test edilir.
- Her kilometre taşı (KT) bitince bir kez bağımsız gözden geçirme yapılır.
- Test, ekran görüntüsü ve Windows derlemesi GitHub'da.
- Harcama kuralı geçerli: toplu commit; belge commit'lerinde CI çalışmaz.
- Kredi harcayan ya da büyük işe girmeden önce kullanıcıya sorulur.

## KT1 — Oynanış çekirdeği (plan hazır: plans/2026-12-01-combat-arena-kt1.md)
- **Hedef:** Arenada koşup, kayıp, dash atıp, duvardan sekip mankeni tabanca ve muştayla dövmek. Hissi oturtmak.
- **Teslim:** Kolezyum arenası (kodla), Ultrakill hareketi, tabanca ve muşta (parry altyapısı), hedef manken (hasar sayıları, DPS), HUD, ayarlar, geçici sesler, Windows derlemesi.
- **Senden:** Oyna, hissi söyle ("dash kısa", "zıplama ağır" gibi). Değerleri tek bir tablodan ayarlarım.
- **Tahmini push:** 7 (görev başına en fazla bir).

## KT1.5 — His ayarı ve cila (kısa tur)
- Senin geri bildirimine göre hız ve zıplama değerleri.
- Kamera sarsıntısı, vuruş duraksaması (hit-stop), ses dengesi.
- Arena düzeni: siperler, kapaklar, tribün yolları.

## KT1.6 — Optimizasyon ve cila (sıradaki sürüm, kullanıcı kararı 2026-12-03)
- **FSR modları:** Ölçekleyici FSR 1.0 / 2.2 seçilince "FSR mode" çıkar (Native AA %100, Quality %67, Balanced %59, Performance %50, Ultra Performance %33); render ölçeği moddan gelir. Elle kaydırıcı "Custom" mod olarak kalır. Hazır ayarlar buna göre (ör. High = FSR 2.2 Quality).
- **F3 paneli düzeltmeleri:** gerçek çıkış çözünürlüğü (pencere pikseli) ve iç 3D çözünürlüğü; "script" yerine toplam kare süresi ve gerçek betik süresi ayrı.
- **Ekran kartı optimizasyonu:** Kullanıcı ölçümü (RTX 3050 Laptop, 1080p, Custom, %100): 45 FPS, GPU 23.5 ms, CPU render 0.7 ms, 223 draw call, 125k üçgen → piksel/efekt yükü. Efekt başına ms ölçümüne göre (SDFGI, SSIL, SSR, hacimsel sis ışık sayısı, yumuşak gölge kalitesi) görüntüyü en az etkileyen ucuzlatmalar.
- **Cila:** genel his, menü ve HUD ince ayarları.

## KT2 — LAN çok oyunculu (C yolu)
- **Hedef:** İki bilgisayar aynı ağda: biri ev sahibi, öteki IP ile katılır, birbirleriyle düello.
- **Teslim:**
  - Ev sahibi olma ve katılma menüsü.
  - Sunucu yetkili oyun: hareket tahmini ve düzeltmesi aynı `Movement.step` fonksiyonuyla; gecikme telafili isabet.
  - Rakip karakter (geçici model), can, ölüm ve yeniden doğma.
  - Tur ve skor: ilk 5 öldüren kazanır.
- **Eşleştirme altyapısı (derinleştirilecek):** LAN'da oda bulma (yayın/broadcast ile otomatik sunucu listesi), bağlantı durumu, kopma/yeniden bağlanma, sürüm kontrolü; ağ katmanı soyut tutulur ki KT3'te Steam eşi aynı arayüze takılsın.
- **Test:** CI'da iki oyun kopyası birbirine bağlanır. CI süresi artar, bu yüzden sadece ağ kodu değişince çalışır.
- **Senden:** Evde iki bilgisayarla (ya da bir arkadaşla) gerçek deneme.

## KT3 — Steam ve eşleşme
- **Hedef:** Steam lobileri, arkadaş daveti, otomatik eşleşme.
- **Teslim:** GodotSteam eklentisi, Steam ağ eşi (KT2'deki LAN eşinin yerine takılır), lobi listesi ve hızlı eşleşme.
- **Önce test:** Steam'in ücretsiz test uygulaması (Spacewar, App ID 480) üzerinden çok oyunculu deneme; ardından rafine MP altyapısı (lobi, davet, eşleşme, NAT aşma Steam ağıyla).
- **Senden:** Steamworks hesabı ve App ID (tek seferlik 100 dolar) yayın aşamasında. Geliştirme ve testte 480 kullanılır.

## KT4 — Görsel ve ses kimliği
- **Hedef:** Greybox'tan gerçek görünüşe: retro biçim, modern ışık.
- **Teslim:**
  - Birinci şahıs el ve silah modelleri, rakip karakter modeli ve animasyonları.
  - Arena için taş, kum, kemer ve heykel modelleri; dokular.
  - Gerçek sesler ve müzik.
- **Senden:** Model ve ses paketleri, ya da CC0 paket onayı, ya da Meshy (kredi; her seferinde sorulur).

## KT4.5 — Animasyon ve silah cilası (kullanıcı kararı 2026-12-06)
- Animasyonlar baştan sona elden geçer: rakip karakterin geçişleri, ayak kayması, tırmanma/kayma/tekme klipleri, birinci şahıs el ve bacaklar.
- Silahlar: şarjör değiştirme ve doldurma animasyonları, nişan alma (gez-arpacık, dürbün) hizası ve geçişi her silah için tek tek ayarlanır.
- Birinci şahıs silah ve el modelleri: Sketchfab'dan temaya uygun, retro low-poly modeller (CC0 / CC-BY, kullanıcı onayıyla).
- Çok oyunculuda gerçek mermi (şimdilik çevrimiçi hitscan kalır).
- Karakter animasyonunu AnimationTree + BlendSpace2D'ye taşımak (şimdilik AnimationPlayer + AnimDriver), üst gövdeye ayrı ateş/doldurma katmanı.
- Botun bar salınmasını ve kancayı parkur zincirinde kullanması; harita akışını oyuncu oyun testinden sonra ölçüm verisiyle düzenlemek.

## KT5 — İçerik ve oyun modları (sırası ve kapsamı o zaman konuşulur)
- Yeni silahlar (pompalı, raylı tüfek...), yakın dövüş kombinasyonları, ikinci arena.
- Oyun modları: 1v1 düello, herkes herkese, kalan son kişi.
- İlerleme: kozmetikler, istatistikler.

## Her KT'nin bitişi
1. CI yeşil (testler, duman testi, ekran görüntüleri).
2. Bağımsız gözden geçirme ve düzeltmeler.
3. Windows derlemesi sana gönderilir, kısa Türkçe özetle.
