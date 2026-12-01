# Combat Arena — Yol Haritası

Çalışma şekli: kodu Claude yazar, bütün görevleri bu oturumda kendisi yapar ("kendim yaparım").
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

## KT2 — LAN çok oyunculu (C yolu)
- **Hedef:** İki bilgisayar aynı ağda: biri ev sahibi, öteki IP ile katılır, birbirleriyle düello.
- **Teslim:**
  - Ev sahibi olma ve katılma menüsü.
  - Sunucu yetkili oyun: hareket tahmini ve düzeltmesi aynı `Movement.step` fonksiyonuyla; gecikme telafili isabet.
  - Rakip karakter (geçici model), can, ölüm ve yeniden doğma.
  - Tur ve skor: ilk 5 öldüren kazanır.
- **Test:** CI'da iki oyun kopyası birbirine bağlanır. CI süresi artar, bu yüzden sadece ağ kodu değişince çalışır.
- **Senden:** Evde iki bilgisayarla (ya da bir arkadaşla) gerçek deneme.

## KT3 — Steam ve eşleşme
- **Hedef:** Steam lobileri, arkadaş daveti, otomatik eşleşme.
- **Teslim:** GodotSteam eklentisi, Steam ağ eşi (KT2'deki LAN eşinin yerine takılır), lobi listesi ve hızlı eşleşme.
- **Senden:** Steamworks hesabı ve App ID (tek seferlik 100 dolar). Geliştirme sırasında herkese açık test kimliği (480) kullanılır.

## KT4 — Görsel ve ses kimliği
- **Hedef:** Greybox'tan gerçek görünüşe: retro biçim, modern ışık.
- **Teslim:**
  - Birinci şahıs el ve silah modelleri, rakip karakter modeli ve animasyonları.
  - Arena için taş, kum, kemer ve heykel modelleri; dokular.
  - Gerçek sesler ve müzik.
- **Senden:** Model ve ses paketleri, ya da CC0 paket onayı, ya da Meshy (kredi; her seferinde sorulur).

## KT5 — İçerik ve oyun modları (sırası ve kapsamı o zaman konuşulur)
- Yeni silahlar (pompalı, raylı tüfek...), yakın dövüş kombinasyonları, ikinci arena.
- Oyun modları: 1v1 düello, herkes herkese, kalan son kişi.
- İlerleme: kozmetikler, istatistikler.

## Her KT'nin bitişi
1. CI yeşil (testler, duman testi, ekran görüntüleri).
2. Bağımsız gözden geçirme ve düzeltmeler.
3. Windows derlemesi sana gönderilir, kısa Türkçe özetle.
