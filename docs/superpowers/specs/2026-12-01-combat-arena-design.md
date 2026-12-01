# Combat Arena — Tasarım (Kilometre Taşı 1)

## Amaç
Hızlı, akıcı, birinci şahıs bir düello oyunu. Hedef his:
- **Hareket:** Ultrakill gibi, momentum ve hava hakimiyeti olan, "akan" bir hareket.
- **Görünüş:** Quake ve Half-Life tadında retro.
- **Mekân:** Gladyatör filmindeki Kolezyum'dan esinlenmiş, dikey bir arena.

Son hedef: LAN'da ve Steam eşleşmesiyle iki oyunculu düello.

Kilometre Taşı 1 (KT1): bizim karakterimiz, tabanca ve muşta ile arenada hareketsiz bir hedef mankene karşı. Kod baştan ağa hazır kurulur.

## Hedefler (KT1)
- Ultrakill tarzı hareket:
  - Koşu, zıplama.
  - Kayma: momentum korunur.
  - Dash: havada da çalışır, 3 dayanıklılık çubuğu.
  - Duvardan sekme: yere değmeden en fazla 3 kez.
  - Yere çakılma (slam) ve çakılma sonrası sıçrayış.
  - Coyote süresi ve zıplama tamponu.
- Tabanca: anında isabet (hitscan); kafaya vuruş çift hasar; şarjör ve doldurma; namlu parlaması, mermi izi, delik izi.
- Muşta: yakın dövüş yumruğu (F): hasar ve geri itme. Parry altyapısı: zamanında yumruk, gelen mermiyi geri savurur. KT1'de mermi atan yok, mantığı sadece testle doğrulanır.
- Hedef manken: 1000 can, 3 saniye vurulmazsa yenilenir. Kafa ve gövde bölgeleri var; uçan hasar sayıları ve DPS göstergesi.
- Kolezyum arenası (kodla üretilir, dış model gerekmez):
  - Ortada yaklaşık 70×50 m eliptik kum zemin ve siper sütunları.
  - Çevresinde 3 kat tribün, kemerli sütun halkası, katları bağlayan rampa ve merdivenler, en üstte yürüme yolu.
  - Zeminde açık kapaklar ve alttaki tünel halkası (yeraltı geçitleri).
- Retro görünüş + modern ışık:
  - Keskin pikselli düşük çözünürlüklü dokular (kum, taş, tuğla), Python ile üretilir.
  - Gün batımı güneşi ve gerçek zamanlı gölge, birkaç meşale ışığı.
  - Sis, hafif parlama (glow), SSAO.
- Hedef performans: senin dizüstünde (RTX 3050) 1080p'de 100+ FPS.
- Arayüz:
  - Oyun ekranı (HUD): nişangâh, can, dayanıklılık çubukları, mermi, hız göstergesi, FPS.
  - Ayarlar: fare hassasiyeti, görüş açısı (FOV), ses.
- Geçici sesler: tabanca, yumruk, adım, dash, kayma. Kodla üretilir, sonra CC0 ya da senin paketinle değişir.
- Bütün oyun içi metinler İngilizce.

## Hedef dışı (KT1)
- LAN, Steam ve eşleşme. Bunlar KT2.
- Karşı tarafta hareket eden ya da saldıran rakip; menü akışları; skor ve tur sistemi.
- Gerçek 3D model, el ve silah modelleri. KT1 sade biçimlerle yapılır (greybox ama ışıklı ve dokulu).

## Olmaması gerekenler (çalışsa bile başarısızlık sayılır)
- Hareket "ağır" ya da kaygan hissettirirse. Kare hızı düşünce ya da hız kazanınca hissin bozulması.
- Fizik takılmaları: rampada sekme, kenara takılma, yüksek hızda duvardan geçme.
- Ağa geçişte baştan yazılması gerekecek bir kod yapısı.

## Kısıtlar
- Godot 4.7.2, GDScript. Yerelde Godot yok: bütün test, ekran görüntüsü ve Windows derlemesi GitHub Actions'ta. Önceki projedeki düzen aynen taşınır.
- Kodun tamamını Claude yazar. Görselde Claude karakter ya da model çizmez: kodla üretilen geometri ve dokular serbesttir, model ve sanat kullanıcıdan ya da onaylı CC0 paketlerden gelir.
- Harcama kuralı: toplu commit; belge değişikliklerinde CI çalışmaz; büyük işten ve kredi harcayan işten önce sorulur.

## Seçenekler (konuşmada seçildi: B, sonra C)
- **A. Önce tek kişilik, ağ sonra.** En hızlısı, ama LAN'a geçince hareket ve silah kodu büyük ölçüde baştan yazılır.
- **B. Ağa hazır iskelet, şimdilik tek kişi.** Seçildi. Biraz daha fazla kod, ama ağ testi yok ve CI süresi artmaz.
- **C. LAN'ı hemen kur.** İş ve CI süresi şimdiden artar. B tamamlanınca bu yola geçilecek.

## Yapı (B)
- **Ağ oturumu (autoload, adı `Net`):** KT1'de Godot'nun yerleşik çevrimdışı eşi kullanılır: oyuncu kendi kendinin sunucusudur. KT2'de bu eşin yerine LAN (ENet) ya da Steam eşi takılır; oyun kodu değişmez.
- **Girdi:** Her fizik adımında tuşlar bir `PlayerInput` kaydına çevrilir: hareket yönü, bakış açısı, tuş bitleri, adım numarası. Oyuncu kodu tuşları değil bu kaydı okur. KT2'de kayıtlar ağdan gider.
- **Hareket:** Hareket, `Movement.step(state, input, dt)` adlı saf bir fonksiyondur. Sahne düğümüne bağlı değildir, birim testle doğrulanır. Sabit 60 Hz fizik adımında çalışır. KT2'de istemci tahmini ve sunucu düzeltmesi aynı fonksiyonu kullanır.
- **Hasar:** Bütün hasar `Health` bileşeni ve `DamageInfo` (miktar, bölge, kaynak, tür) üzerinden gider. Vuruşa sunucu karar verir: tabanca ışını ve yumruk konisi sunucuda hesaplanır.
- **Silahlar:** Değerleri (hasar, atış hızı, şarjör, menzil) veri dosyasındadır. Yeni silah eklemek tablo satırı eklemek demektir.
- **Arena:** Kodla oluşturulur: hafif mesh'ler ve statik çarpışma gövdeleri. Ölçüleri tek bir yerde tutulur.

## Başlangıç değerleri (oynanışla ayarlanacak)
| Özellik | Değer |
|---|---|
| Yerde koşu | 12 m/s |
| Zıplama hızı | 10 m/s (oturaklı his güncellemesi) |
| Yerçekimi | 32 m/s² |
| Kayma | +4 m/s ilk itki, sonra yavaşça söner; kayarken zıplamak hızı korur |
| Dash | 0,15 sn boyunca 26 m/s, yerçekimi askıda; 3 çubuk, çubuk başına 1 sn yenilenme |
| Slam | -45 m/s; yere değdikten sonra 0,2 sn içinde zıplarsan yüksek sıçrayış |
| Tabanca | gövde 20, kafa 40; 0,18 sn yarı otomatik; 12 mermi; 1,1 sn doldurma |
| Muşta | 35 hasar, 2,2 m menzil, 0,45 sn bekleme, güçlü geri itme; duvara/sütuna yumruk: 13 m/s sekme, havada en fazla 2 |
| Görüş açısı | 100°, yüksek hızda en fazla +10° |

## Tuşlar
| Eylem | Tuş |
|---|---|
| Hareket | WASD |
| Bakış | Fare |
| Zıplama | Space |
| Dash | Shift |
| Kayma (yerde) / Slam (havada) | Ctrl ya da C |
| Ateş | Sol tık |
| Yumruk | F |
| Doldurma | R |
| Menü | Esc |

## Testler ve CI
- **Birim testleri:**
  - Dash mesafesi.
  - Kaymada hızın korunması.
  - Duvardan sekme sınırı.
  - Slam sıçrayışı.
  - Coyote süresi ve zıplama tamponu.
  - Tabancanın atış hızı, kafa/gövde hasarı, şarjör ve doldurma.
  - Muşta konisi ve parry penceresi.
  - Mankenin yenilenmesi.
- **Duman testi:** Arena açılır, betikle hareket edilir, ateş edilir, yumruk atılır.
- **Ekran görüntüleri:** Arena genel görünüş, ateş, kayma, yumruk.
- **Windows derlemesi:** Her `main` push'unda "son-surum" sürümüne yüklenir.

## Kullanıcıdan istenenler (sonra)
- Görsel ve ses paketleri ya da CC0 onayı (KT1 sonrası).
- Steamworks hesabı ve App ID (KT2'nin Steam kısmı; geliştirme için 480 kullanılabilir).

## Geliştiriciye bırakılanlar (Claude'un kararları)
- Arena ölçüleri, kapakların yerleri, tribün yükseklikleri.
- Doku çözünürlüğü (64–128 px) ve ışık ayarları.
- Görüntü sallanması (view bob), sarsıntı ve eğilme miktarları.
