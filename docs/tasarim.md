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

## Modeller (kullanıcının verdiği paketler, hepsi ticari kullanıma açık)
- Karakter: Quaternius Universal Base Characters "Superhero Male" (CC0). UAL1 (tabanca, yumruk, vuruş tepkisi, koşu, zıplama) ve UAL2 (kanca, savrulma, kayma) animasyonları `tools/bake_character.py` ile bu iskelete aktarılır (yerel dinlenme farkı; sadece pelvis konumu ölçekli). Çıktı: `assets/models/gladiator/`.
- Birinci şahıs: aynı karakter, kafası gizli, göz kameraya oturur. Sağ kol + gövde tabanca animasyonlarını, sol kol gard/jab'ı ayrı oynatıcılarla oynatır (kemik kümeleri ayrık).
- Silahlar (Pre-Alpha 7): altı Sketchfab modeli (CC BY 4.0), oyun değerleri `WeaponDefs` tablosunda.
- Birinci şahıs (v0.7.1): silah kamera uzayında tasarlanmış yerde durur, eller ona iki kemikli IK ile uzanır
  (sağ el kabzada, sol el tabancalarda ikinci el / uzun silahlarda ön tutamak). Kollar 68° görüş açısıyla çizilir
  (kamera FOV'undan bağımsız: düğüm x,y'de ölçeklenir). Doldurma = silahın kendi mekanizma animasyonu (zaman eşlemeli
  parçalar) + silahın kavrama noktası etrafında dönmesi + sol elin şarjör/silindir/fişek/kurma kolunu takip etmesi +
  olaylarda ses. Hepsi `tools/vm/` içinde Godot'suz önizlenir (`reload.py <silah>`, `layout.py`) ve
  `tools/vm/gen_data.py` ile `scripts/combat/viewmodel_data.gd` üretilir; değerler oradan değiştirilir.
- Arbalet, Luger ve Contender Blender'dan temiz yapıyla yeniden dışa aktarıldı (arbaletin kolları ve kök hareketi atıldı;
  kiriş ve kurma kolu artık Godot'da doğru oynar). Revolver, pompalı ve tüfek deri bağlama pozları Blender'da
  bozulduğu için orijinal haliyle kaldı.
- Sesler: her silaha ayrı atış sesi ve doldurma parça sesleri, kanca için fırlatma/takılma/bırakma (`tools/gen_weapon_sfx.py`).
  Toggle Pistol (8, hızlı) · Steam Revolver (6) · Hand Cannon (tek atım, 85) · Drum Shotgun (8 saçma) · Wheellock Rifle (tek atım,
  uzun menzil) · Crossbow (tek atım, kafa x2.5).
- Silah seçimi: Q'ya kısa bas = önceki silaha anında geç; Q basılı = Doom Eternal tarzı tekerlek (tek oyunculuda zaman
  yavaşlar); 1-6 / fare tekerleği = Half-Life tarzı üst şerit. Değişim 0.18 sn, yarım doldurma iptal.
- Girdi tamponu: erken basılan ateş/yumruk 0.15 sn bekletilir, silah hazır olunca çıkar (tıklama kaybolmaz).
- Karakter (kukla ve rakipler): "Sci-FI Warrior Armor" (Vasian-Digital3D, CC BY 4.0, Character Creator iskeleti).
  `tools/bake_warrior.py` animasyonları gladyatörden dünya uzayında aktarır (T-pose/A-pose farkı kol yönleri hizalanarak
  giderilir). Birinci şahıs kollar şimdilik gladyatörde. Kukla: vurulunca Hit_Head / Hit_Chest.
- Model yüklenemezse greybox görünüm devreye girer.
- Mesh2Motion (CC0, 250 insan animasyonu) aynı iskelet ailesinde: `tools/m2m_decompress.mjs` meshopt sıkıştırmasını açar, `bake_character.py` seçilenleri "M2M_" önekiyle ekler (tekmeler, kaçışlar, yan adım, duvar koşusu, zafer, dalga geçme, ölüm, yaralı bekleme, depar, tek el tabanca). Yeni animasyon eklemek: M2M sözlüğüne ad ekle, aracı yeniden çalıştır.
- Mesh2Motion web uygulaması (app.mesh2motion.org) ileride Meshy vb. ile üretilen yeni karakterleri otomatik iskeletlemek için kullanılabilir.

## Dokular, HUD ve açılış
- Kum, kumtaşı, tuğla, mermer dokuları ve HUD ikonları (kalkan-kalp, mermi, kanatlı sandalet, defne) SpriteCook ile üretildi. `tools/import_textures.py` dikişleri yumuşatır, 512 px'e indirir, normal haritası üretir, ikon sayfasını böler. Ahşap hâlâ `gen_textures.py` ile.
- Açılış ekranı (TitleScreen): eski projenin kalp-tüy logosu, nabız gibi atar; aynı logo pencere/exe ikonu (icon.png, icon.ico) ve açılış resmi. Duman testi ve ekran görüntülerinde açılış atlanır.

## Görsel kalite (karanlık retro arena)
- Saat: kan kırmızısı son ışık, fırtınalı gece göğü. Asıl ışık: 12 meşale (yarısı gölgeli) ve zeminde 4 büyük ateş çanağı (gölgeli, hacimsel sise ışık verir). Alevler parçacıklı ve HDR, parıltıyı tetikler.
- Ortam: AgX tonlama, SDFGI global aydınlatma, hacimsel sis, SSAO, SSR ve SSIL (Ultra), yumuşak glow. Kalite: duraklat menüsünde Graphics (Low / High / Ultra), ayarlarda saklanır.
- Dokular 1024 px, doğrusal + anizotropik süzme (keskin piksel yok), normal ve pürüzlülük haritası. MSAA 2x + SMAA, 8K gölge haritaları, yumuşak gölge kalitesi en yüksek.
- Son işlem (assets/shaders/post.gdshader): keskinleştirme, kenarda renk sapması, gölge-soğuk / ışık-sıcak ayrımı, vinyet, film greni.

## Sütunlar, barlar, kanca
- Siper sütunları iki eksene göre simetrik dört çift: (±7, ±6) ve (±15, ±4). Her çiftin arasında 3.6 m yükseklikte bronz bar (çarpışmasız).
- Bar: havada eller (ayağın 2.05 m üstü) bara 0.75 m yaklaşınca tutunursun; asılıyken yerçekimi yok. Zıplama bakılan yöne fırlatır (yatay 15, yukarı 12 m/s), çömelme bırakır. Bırakınca 0.35 sn tekrar tutunma yok.
- Kanca (sağ tık): 45 m ışın, duvara/sütuna/kuklaya takılır. Basılı tuttukça ip 9 m/s sarılır ve çapaya 30 m/s² çeker; ip gerginken dışarı doğru hız silinir (sarkaç salınımı), yerçekimi ve havada yön verme sürer. Bırakınca ya da zıplayınca kopar, momentum korunur. Görüntü: elden çapaya sarkabilen ip ve metal kanca ucu.

## Optimizasyon
- Kalite presetleri (Settings.apply_quality): Low = %67 çözünürlük + FSR, FXAA, ateş gölgeleri ve sis/SSAO kapalı; High (varsayılan) = %85 + FSR, SMAA, hacimsel sis 64³, yarım çözünürlük SSAO, ateş çanağı gölgeleri; Ultra = tam çözünürlük + SDFGI (yarım çözünürlük, 3 kademe), SSR, SSIL.
- MSAA kapalı (Forward+'ta parçacıklarla pahalı); SMAA/FXAA kullanılır. Gölge atlasları 1K-4K, yumuşak gölge düşük kalite.
- Meşaleler gölgesiz ve uzaklıkla sönümlenir; gölgeyi sadece 4 ateş çanağı düşürür, uzakta gölge kapanır.
- Gökyüzü durağan (TIME yok): yansıma haritası her karede yeniden hesaplanmaz. 128 radyans, kademeli işleme.
- Alevler GPU parçacıkları; toz 90 parçacık. Dokular VRAM sıkıştırmalı (BPTC/S3TC, normal haritaları BC5), mipmap'li (.import dosyaları depoda).

## Kanca v2, HUD, grafik menüsü, his
- Kanca: takılınca ani çekiş (9 m/s) ve yerden kalkış; basılı tutunca çapaya 62 m/s² (ip yönünde 34 m/s'ye kadar), yerçekiminin %55'ini ip taşır, yanal hız korunur (salınım). Çapaya 2.5 m kala sapan gibi bırakır (+6 yukarı). Kancalıyken Space: yatay hız ×1.18 + zıplama. Nişan affı: ince ışın ıskalarsa 0.6 m küre taraması. Menzil 50 m; nişangâhta halka kancalanabilir hedefi gösterir.
- His: düşerken yerçekimi ×1.3, yerde ivme 100 / sürtünme 8.5, 14 m/s üstü sert inişte kısa hız kaybı ve sarsıntı (kayarak inince yok).
- HUD: tema (UiTheme) ile bronz kenarlı paneller; can sayısı + gecikmeli hasar çubuğu + düşük canda nabız gibi kızaran kenarlar; 3 parçalı stamina; mermi sayısı + fişek dizisi + şarjör ilerlemesi; hız göstergesi. İsabette küçük çarpı (kafa: kırmızı) ve kısa "tık" sesi.
- Ayarlar (pause ve açılış ekranından): Graphics (Low/Medium/High/Ultra preset + render ölçeği, FSR 1/2.2, AA, MSAA, gölge kalitesi, ateş gölgeleri, doku süzme, SSAO, SSIL, SSR, SDFGI, sis, bloom, film greni; elle değişince Custom), Display (pencere modu, VSync, FPS sınırı, FOV, FPS göstergesi), Controls, Audio.
- Görüntüyü değiştirmeyen optimizasyon (2): birleşik arena mesh'leri 12 açısal dilim + orta parçaya bölünür (kamera ve gölge küpleri görünmeyen dilimleri çizmez). Toz, kıvılcım, isabet parçacıkları, kanca ucu ve etiketler gölge düşürmez: hareket eden parçacıklar her karede bütün gölge haritalarının yeniden çizilmesine yol açıyordu. Zemin, kemer içi, pencere ve sancak düzlemleri gölge düşürmez (yüzeye yapışık, fark görünmez). Ayrı render ve fizik iş parçacıkları denendi, Godot 4.7.2 de hata verdiği için kapalı.

## KT1.6: FSR modları, F3, sürüm
- FSR 1.0 / 2.2 seçilince "FSR mode": Native AA %100, Quality %67, Balanced %59, Performance %50, Ultra Performance %33; render ölçeği moddan gelir, kaydırıcı sürüklenirse "Custom". Mipmap sapması ölçeğe göre ayarlanır (dokular bulanıklaşmaz). Hazır ayarlar: Low = FSR 1 Performance, Medium = FSR 2.2 Balanced, High = FSR 2.2 Quality, Ultra = yerel çözünürlük.
- Yumuşak gölge en yüksek kademede "high" (ultra yerine): gözle fark yok, örnek sayısı yarı.
- F3: gerçek pencere çözünürlüğü ve iç 3D çözünürlüğü, FSR modu, bizim betiklerin süresi (game logic) ayrı.
- Sürüm: project.godot `config/version` + `config/version_label` (Pre-Alpha N, v0.N.x). Açılış ekranı, Esc menüsü ve F3'te görünür; exe dosya bilgisinde de var. Gönderilen zip adı: CombatArena-PreAlphaN-v0.N.x.zip.

## KT2: LAN çok oyunculu (Pre-Alpha 6)
- Menü: Practice (kukla ile tek başına), Host LAN, Join LAN (yerel ağdaki odalar UDP yayınıyla kendiliğinden listelenir, IP ile doğrudan katılım da var), Settings > Controls'ta oyuncu adı.
- Mimari (karar): her oyuncu kendi hareketini yerelde simüle eder (Movement.step, gecikmesiz his) ve durumunu 30 Hz yayınlar; sunucu hız sınırı denetler (70 m/s üstü ışınlanma yok sayılır). Hasar, can, ölüm, skor sunucuda. Rakipler 100 ms geriden yumuşak çizilir; atış/yumruk sunucuda atan kişinin gördüğü âna (en fazla 400 ms) geri sarılarak kafa küresi + gövde kapsülüne karşı denetlenir, arena duvarı arkası elenir. Yumruk geri itmesi kurbana gönderilir.
- Ağ katmanı soyut: NetTransport (EnetTransport = LAN; SteamTransport KT3'te aynı yere takılır). NetSession taşıyıcıyı bilmez.
- El sıkışma: sürüm farklıysa reddedilir; en fazla 4 oyuncu; aynı ad varsa numara eklenir. Kopan oyuncunun skoru 2 dk saklanır, aynı adla dönünce geri gelir. İstemci kopunca "Reconnect / Main Menu".
- Maç: ilk 5 öldüren kazanır, 6 sn sonra sıfırlanır; ölünce 2 sn sonra rakiplerden en uzak doğma noktasında doğulur. HUD: skor + ping, öldürme akışı, ortada mesajlar. Çok oyunculuda Esc menüsü oyunu durdurmaz.
- Test: CI'da iki süreç (ev sahibi + 127.0.0.1'e katılan); katılan ev sahibine ateş eder, sunucu isabeti onaylar.

## Pre-Alpha 8: Nullhusk'tan alınan dersler (v0.8.0)
- Referans: Nullhusk (brütalist beton, hareket ağırlıklı FFA). Alınanlar: canlı sol el, kenara tırmanma, güçlü vuruş/öldürme geri bildirimi, beton harita.
- Kenara tırmanma: havada ileri basarken önündeki kenar ayaklardan 0.45-2.3 m yüksekse ve üstünde yer varsa kendini çekersin; önceki yatay hız bitince geri gelir (Movement.mantle, saf fonksiyon + test).
- Silah hissi: hıza göre gecikme/eğilme, bakışta dönerek gecikme, inişte yaylanma, kayarken yana yatma (Viewmodel.motion_offset).
- Sol el: havada öne uzanır, kancayı tutar (ip elden çıkar), kenara basar, kayarken yere uzanır; ateş edince silaha döner.
- Kamera: duvarda 10°, kayarken 4°, dash yönüne 5° yatma.
- Geri bildirim: isabette nişangâhtan beyaz çizgiler, öldürmede bir anlık siyah-beyaz mürekkep karesi + "KILLED" + kill sesi, hasarda kenardan kırmızı çatlaklar (post.gdshader: ink, hurt, desat).
- Manken artık ölür (400 can), devrilir, 1.8 sn sonra kalkar.
- Silo Yard haritası (SiloBuilder): kalıp tahtası izli beton (tools/gen_concrete.py), bulutlu gri gök, soluk renk; 0 / 7 / 9 / 19.5 m katmanları, iki rampa, dört kule, köprüler, asılma barları, sodyum lambaları.
- Harita seçimi açılış ekranında ("Map:"), ayarlara kaydedilir; çok oyunculuda ev sahibinin haritası katılana gönderilir (_map RPC), doğma noktaları haritaya göre (Maps).

## Pre-Alpha 9 (v0.9.0): videonun geri kalanı + kullanıcının HUD çizimi
- Tekme (F, kick boost): bacak görünür (FpLegs). Duvara tekme yüzeyden fırlatır (15 m/s), havada yere tekme yukarı sıçratır (pogo 13 m/s), havada rakibe tekme geri sektirir; yere değmeden en fazla iki sekme.
- Duvar kayması: havada duvara bastırırken düşüş 3.5 m/s'ye iner; toz/kıvılcım, sürtünme sesi, sol el duvara basar; duvardan zıplama ile çıkılır.
- Birinci şahıs bacaklar: gladyatör modelinin göğüsten yukarısı gizli; koşu/yan adım/zıplama/kayma/tekme animasyonları.
- El bombası (G): 2 tane, 7 sn'de bir dolar; seker, 1.6 sn'de patlar; 5.5 m yarıçap, 95 hasar, itiş (el bombası zıplaması). Patlama: Kenney Smoke Particles ateş topları ve kara duman (tools/import_kenney.py). Çevrimiçi: atan simüle eder, hasara ev sahibi karar verir.
- HUD: kullanıcının çizimi (miğferli kafatası + parşömen, tools/cut_hud_art.py), Pirata One yazı tipi; can çubuğu kırmızı mürekkep, dash elmasları, mürekkep mermiler, bomba göstergesi; portre hasarda sarsılır.
- Nişangâh: ayarlar > Display: Classic + 6 çizim nişangâh, boyut, orta nokta.
- Rakipler tekme ve duvar kayması animasyonu gösterir; yan adım animasyonları artık döngüde (hata düzeltmesi).

## Kürek (v0.9.1)
- V: istihkâm küreği ile hızlı yakın dövüş. Silah iner, sağ el küreği sağ üstten sola çapraz savurur, sonra silaha döner (0.62 sn).
- Hasar 60, menzil 2.6 m, koni 40°, bekleme 0.7 sn, itiş 13. Vuruş savuruşun ortasında (0.13 sn) iner: isabette hitstop, sarsıntı; duvara değerse kıvılcım ve çınlama.
- Savuruş süresince ateş edilemez. Ağda sunucu doğrular (`_server_melee` kind=1); uzak oyuncuda Melee_Hook oynar.
- Model: "Omoplate De Sapeur" (TwilightFox, CC BY 4.0), `tools/prepare_melee.py` ile hazırlanır.

## Hareket rafinesi (v0.10.0)
- Kayma artık sonsuz değil: sürtünme (3 m/s² + hızın %35'i) ile söner, 5 m/s altında biter. Ctrl basılı kalırsa 5 m/s çömelerek yürünür; yeniden kaymak için Ctrl bırakılıp basılır. Kayarken yön hafifçe çevrilebilir.
- Duvar tırmanışı: ivmeyle (≥6 m/s) duvara çarpıp ileri basmaya devam edersen sekmeden ~0.5 sn yukarı koşarsın (9.5 m/s). Üstte kenar varsa tırmanma devralır; zıplarsan duvardan geri fırlarsın. Yere değmeden bir kez. Çarpış hızı ~0.2 sn hatırlanır: koş, duvara çarp, zıpla da olur.
- Tekme boost: itki 17, en az 9.5 yukarı, duvar boyunca momentum ×1.1 ve bakış yönünün duvardan yansıyan kısmına +8. Toz halkası, ses, FOV vuruşu, sarsıntı ve kısa duraksama.
- Yer ivmesi 90, sürtünme 7 (biraz kayarak durur), hava ivmesi 26, adım sallanması.
- Silah ağırlığı: duruş değişimleri az sönümlü yayla (k 170, ζ 0.62) — hafif taşar ve oturur; adımda sekiz çizen salınım.
- Nişangâh: kanca halkaları kaldırıldı. Kanca tutacak yer varsa orta nokta büyür ve camgöbeği olur; kancalıyken altın.

## Spillway haritası (v0.10.0)
- 116×116 m baraj savağı. Ortada 4 m derin, 88 m kanal: yan yamaçlar ~27° (kayarak inilir), kuzeyde basamaklı savak, tabanda su oluğu.
- İki yanda basamaklı bloklar: 5 / 10 / 15 / 20 m teraslar (her kat 5 m: koşup duvara tırmanma + kenara çekilme ile çıkılır). Batı bloğunun kuzeyinde, doğununkinin güneyinde birinci kata rampa.
- Köprüler: 10 m'de iki yüksek köprü (ikinci katları bağlar), 5 m'de geniş orta köprü; kanaldan yükselen ayaklar.
- Kuzeyde duvardan duvara zıplama koridoru (iki 12 m duvar, 4.5 m aralık), güneyde 26 m su alma kulesi (6/12/18 m çıkıntılar).
- Asılma barlı üç sütun çifti, siperler, sodyum lambaları.

## Dövüş hissi (v0.10.0)
- Kan: ete isabette koyu kan fışkırması, arkadaki duvara ve altındaki zemine kan lekesi (çıkartma, 3 çeşit, en fazla 48, 25 sn'de solar). Kürekte daha fazla, tekmede az.
- Parry: tekme el bombasını bakış yönüne 32 m/s ile geri savurur (3.2 m, 55°, fitil en az 0.35 sn kalır). Beyaz parlama, "PARRY", duraksama, çelik çınlaması.
- Beton dokuları 1024 px: duvarda tahta lifi ve budak izleri, ezik kenarlı kalıp delikleri ve pas akıntısı, hava boşlukları, yağmur izi ve kireç çiçeklenmesi, ton lekeleri. Zemin için ayrı perdahlı beton: derzler, mala izleri, kılcal çatlaklar, yağ lekeleri.

## Animasyonlar (v0.10.1)
- 15 Mixamo animasyonu (kullanıcının "Animations" klasörü) Blender'da gladyatör iskeletine bağlandı: dünya uzayında aktarım (hedef kemikler kaynağın dinlenme yönüne hizalanır), kalça boy oranıyla, yatay ilerleme çıkarılır (yerinde), tırmanmalarda dikey ilerleme de. Döngülerin son %18'i ilk kareye yumuşak bağlanır. Kaynak: tools/src/mx_anims.glb, ekleme: tools/merge_mx.py, üçüncü şahıs karaktere aktarım: tools/bake_warrior.py.
- Rakip oyuncu: havada tekme → MX_Flying_Kick, kürek → MX_Shovel_Swing, duvara tırmanma → MX_Wall_Climb_Loop, kenara çekilme → MX_Climb_Up, bara asılma → MX_Hang_Loop, düşüş → MX_Fall_Loop, kayma → MX_Slide (kayış bölümünde bekler), geri koşu → MX_Run_Back_Loop. Klip hızları ve başlangıçları RemotePlayer.CLIP_TUNE'da.
- Manken: kürek darbesinde MX_Hit_Uppercut (kafa geriye savrulur).
- Sonraki: Cascadeur Auto Physics ile parkur kliplerinde ağırlık/denge.

## Yapay zekâ rakip (v0.11.0)
- Antrenmanda manken yerine "Rival" (Ayarlar → Controls → Training opponent; zorluk: Easy / Normal / Hard / Brutal). Oyuncuyla aynı gövde (Player, is_bot): aynı hareket, silahlar, tekme, kürek, kanca, bomba, kayma, dash, savuşturma. Girdiyi BotBrain her fizik karesinde PlayerInput olarak verir.
- Algı: ~200° görüş + görüş hattı; fark etme birikir (yakın/karşıda/hızlı/ateş eden rakip hemen, uzak ve kenardaki yavaş). Silah sesini duyar, vurulunca saldırganın yerini öğrenir. Son görülen yer ve hız hafızası.
- Nişan: tepki gecikmesi, açısal yay (hafif taşma), hedef çevresinde gezinen hata (takip ettikçe küçülür, hızlar büyütür), zaman zaman kafa. Gövdeye "aşağı yukarı" oturunca tetik; ağır silahta daha sabırlı.
- Silah: uzaklığa göre (yakın pompalı, orta tabanca, uzak top/arbalet/tüfek), sık değiştirmez; boşken/güvendeyken doldurur.
- Hareket: silaha göre tercih edilen mesafe, düzensiz sağ-sol çalımları, dur-nişan, arada zıplama, nişan alındığında ya da vurulunca dash/zıplama, kovalarken kayma ve kayarak zıplama, alçak siperin üstünden atlama, uçurum kontrolü, takılınca zıplama ve yeniden yol.
- Yol bulma: haritanın çarpışma şekillerinden çalışma anında pişirilen gezinme ağı (NavBaker). Görmezse son görülen yere gider, yoksa arar. Hedef yüksekteyse hedefin yakınına kanca atar. Siperdeki hedefe bomba lobu, gelen bombayı tekmeyle geri yollar, yakında tekme/kürek, canı azsa geri çekilir.
- Düello: skor "You N — N Rival", ölen 2.5 sn sonra rakibinden en uzak doğma noktasında doğar. Bot sesleri dünyada konumundan duyulur.

## Ağırlık (v0.11.0)
- Yer ivmesi 76, sürtünme 6 (~0.5 sn'de tam hız, ayak basarak durur), geri dönüşte ivme ×0.75 (ayak diremesi), hava ivmesi 15 (zıplayış bir karar).
- Kamera yüksekliği yaylı (k 230, ζ 0.5): her adımda küçük, inişte düşüş hızıyla büyüyen çöküş, taşıp oturur; kenara çekilirken de. Koşmaya başlarken öne, dururken arkaya hafif eğilme; yürürken yanal salınım.

## Kontroller, mermi ve nişan (v0.12.0)
- Tuşlar: sağ tık nişan, F savuşturma, Q tekme, Tab silah tekerleği, Mouse 5 (ya da E) kanca. Yumruk kalktı, sadece tekme var.
- Tekme yerdeyken yere bakarak atılırsa 13 m/sn zıplatır (zıplama 10); 0.9 sn bekleme. Havada duvar ve pogo sekmeleri aynı.
- Savuşturma (F): 0.2 sn pencere, 0.55 sn bekleme. Pencere boyunca önündeki 2.4 m içinden geçen mermi ya da bomba nişan yönüne döner; geri dönen mermi 1.25 kat hızlı ve 1.5 kat hasarlı, sahibi artık savuşturandır.
- Çevrimdışı silahlar gerçek mermi atar: her karede hızı kadar ışın (tünelleme yok), hafif düşüş (6 m/sn², tatar yayı 14). Hızlar: luger 150, revolver 170, contender 230, pompalı 130, tüfek 320, tatar yayı 75 m/sn. Çevrimiçi şimdilik hitscan.
- Nişan alma: silah 0.16 sn'de namlu bakışa, gez-arpacık ekran ortasına gelir; görüş açısı silaha göre daralır (tabancalar ×0.85, tüfek ×0.28 dürbünlü), fare duyarlılığı görüş açısıyla orantılı düşer, yayılım ×0.55. Tüfekte tam nişanda silah gizlenir, dürbün katmanı çıkar.
- Rakip mermilerin önünü alır (beceriye göre pay), gelen mermiyi beceriye göre savuşturur. Brutal'ın nişanı Hard'a yakın; farkı parkurdan gelir: kayma-zıplama, yere tekmeyle yükseğe sıçrama, havada duvara tekmeyle yön değiştirme, pogo.
- Silo ve Spillway çevre duvarlarındaki pilastrlar kaldırıldı: duvar yüzleri düz, duvarda koşu ve tırmanma takılmaz.

## Hareket çekirdeği, denge, animasyon (v0.13.0)
**Hareket modları ve öncelik** (`Movement.mode`, F3 panelinde görünür): tırmanma (mantle) > salınma > kanca > dash > çakılma > duvar tırmanışı > kayma > duvar kayması > yer > yükseliş/düşüş. Tüm modlar tek bir hız durumunu (`MoveState.velocity`) paylaşır; hiçbiri hızı sıfırlamaz, sadece kendi bileşenini değiştirir.

| Şu an | Gidebileceği | Hız kuralı |
|---|---|---|
| Yer | zıplama, kayma, dash, kanca, tekme | Quake sürtünme/ivme |
| Kayma | kayma-zıplama, kanca, dash | eğim yerçekimi + sürtünme, yatay hız korunur |
| Hava | kanca, bara tutunma, dash, çakılma, duvar tırmanışı/kayması, tekme sekmeleri | hava ivmesi sadece istek yönünde, momentum korunur |
| Kanca | bırakma, zıplayarak fırlama | ip kısıtı + çekiş, bırakınca hız aynen |
| Salınma | çömelerek bırakma, zıplayarak fırlama, kanca | sarkaç; tutunurken hız teğete dönüşür, bırakınca teğet hız aynen |
| Dash | her şey (dash bitince) | dash hızı ya da önceki daha yüksek hız |

- Değişken zıplama: yerden zıplarken tuş yükselişte bırakılırsa dikey hız ×0.5 (tam 1.56 m, kısa ~0.6 m). Tekme, kanca, bar ve duvar takviyeleri kesilmez. Bot tuşu 0.3 sn basılı tutar.
- Eğimli kayma: yüzeyin yatay yerçekimi bileşeni (G·n.y·n_yatay) kaymaya eklenir. 27° yamaçta uç hız ~28 m/s'de sürüklemeyle dengelenir; yokuş yukarı kayma hızla söner.
- Dash, dash yönündeki hız 26'dan fazlaysa onu korur.
- Bar salınması: tutunurken bara dik hız teğete dönüşür (ω = v·t / 2.05), yerçekimi torku, W/S ile pompalama (7 rad/s²), sönüm 0.12/s, en fazla 24 m/s. Çömelme hızı aynen bırakır, zıplama yukarı +10 ve bakılan yönde en az 15 m/s verir (durgunken eski bar fırlatması). Salınırken çarpınca geri seker.

**Silah dengesi** (`WeaponDefs.balance`, her CI'da tablo basılır; can 100):

| Silah | Atış | Gövde | Kafa | Ani DPS | Sürekli DPS |
|---|---|---|---|---|---|
| Luger | 18 | 6 atış / 0.75 sn | 3 / 0.30 | 120 | 49 |
| Revolver | 34 | 3 / 0.64 | 2 / 0.32 | 106 | 52 |
| Contender | 70 | 2 / 2.10 | 1 | 78 | 33 |
| Pompalı | 80 | 2 / 0.75 | 2 / 0.75 | 107 | 62 |
| Tüfek | 70 | 2 / 3.10 | 1 | 58 | 23 |
| Tatar yayı | 60 | 2 / 2.10 | 1 | 60 | 29 |

- Contender 85 → 70 (kafadan tek atış kaldı, gövde değişmedi ama hareket halinde artık sapıyor). Pompalı saçma 11 → 10, kafa çarpanı 1.5 → 1.2: kafadan tek atmıyor.
- Hareket isabeti: yatay hız 8 m/s'den 26'ya kadar silahın `move_spread` derecesi kadar sapma; havada en az yarısı; kayarken ×0.35 (kayma dengeli atış platformu); nişan sapmayı yarıya indirir. Tüfek nişansız 2° ek sapar, dürbünle tam isabet. Bot da aynı kurala tabi.

**Animasyon** (`AnimDriver`, bot ve çevrimiçi rakip): modele AnimationTree kurulur. Yürüme/koşu bir BlendSpace2D (bekleme, yürüme, koşu, depar, geri, sağ, sol; konum = gövdeye göre hız / 12) ve hıza bağlı zaman ölçeği; diğer hareketler Transition düğümünde 0.15 sn çapraz geçişli girişler (kayma klibinin kayış bölümü döngüde); üst gövdede ateş ve doldurma katmanları (OneShot, omurgadan yukarı kemik süzgeci). Ağaç kurulamazsa eski yol: yürüme/koşu klipleri gerçek hıza göre hızlanır/yavaşlar (ayak kayması azalır), ileri-yan-geri geçişlerinde 15° histerezis (sınırda titreme yok), yavaşta yürüme klibi, inişte düşüş hızına göre hafif (9+ m/s) ya da sert (18+ m/s) iniş, kancada kollar ipte, bot salınırken gövde bara doğru yatar.

**Ölçüm** (`tests/sim_metrics.gd`, Brutal, 45 sn, önce → sonra): Silo ortalama hız 11.0 → 10.7, havada %22 → %26; Spillway ortalama hız 8.7 → 10.6, kayma 8 → 41. En uzun takılma 0.7 sn (ciddi ölü bölge yok). Bot barları kullanmıyor.

## Hareket açıkları ve bot parkuru (v0.13.0, devam)
- Hava kontrolü artık hız eklemez: havada yön değiştirilebilir, duruştan koşu hızına çıkılabilir, ama mevcut hızın (ya da 12'nin) üstüne çıkılmaz. Testte havada yana basmak 25 → 27.7 m/s yapıyordu.
- Kanca-zıplama takviyesi (×1.18) en fazla 38 m/s'ye kadar (ya da mevcut hıza) çıkarır. Testte 20 zincir 821 m/s'ye ulaşıyordu.
- Kancayı bırakınca yeni kanca 0.1 sn sonra atılabilir (havada yön değiştirme).
- Yerde Ctrl basılıyken kapsül alçalır (çömelme). Alçak tavanın altında kayma biterse tavan açılana kadar çömelik kalınır, ayağa kalkıp geometriye sıkışılmaz.
- Bot barları kullanır: hedef barın ötesindeyse ve bar 14 m içindeyse koşup atlar, tutunur, hedefe doğru pompalar, hızı hedefe dönük olunca zıplayarak fırlar (beceri: Brutal her fırsatta, Normal arada). Görmüyorsa bırakır. Parkur becerisi kancayı da daha sık kullandırır.
- Ölçüm notu: bot simülasyonunda havada geçen süre ve ortalama hız koşudan koşuya çok değişir (Spillway %32–%62 hava). Takılma (yavaş kalınan hücre) en fazla 0.6 sn; ölü bölge bulunmadı, harita geometrisi değiştirilmedi.

## Hareket durumu yapısı (bölüm 3)
Durum ayrı bir sınıf hiyerarşisi değil, `MoveState` içindeki bayraklar ve tek bir saf adım (`Movement.step`); bu bilinçli bir karar: her geçiş testte doğrudan çağrılabiliyor ve ağ/bot aynı fonksiyonu kullanıyor. Öncelik ve dışlama kuralları fonksiyonların kendisinde:

| Olay | Ne zaman reddedilir | Neyi keser | Hız |
|---|---|---|---|
| Tırmanma (mantle) başlar | bara asılıyken | kanca, dash, çakılma, kayma, duvar tırmanışı/kayması | yatay hız saklanır, bitince geri verilir |
| Bara tutunma | yerde, asılıyken, tırmanırken, bıraktıktan 0.35 sn içinde | kanca, dash, çakılma | bara dik hız salınıma dönüşür |
| Kanca takılır | tırmanırken, asılıyken | kayma, dash, çakılma | +9 m/s çapaya doğru, gerisi korunur |
| Dash | dash çubuğu yoksa | çakılma, kayma | dash yönündeki hız ya da 26, hangisi büyükse |
| Çakılma (havada Ctrl) | zaten çakılıyorsa | dash | yatay sıfır, 45 m/s aşağı (bilinçli: dikey saldırı) |
| Zıplama | yerde/coyote değilse ve duvar yoksa | kayma, duvar tırmanışı | yatay korunur |
| İniş | — | çakılma (yüksek zıplama penceresi açar) | sert inişte (14+ m/s) yatay ×0.85, kayarak/çömelerek inersen korunur |

Girdi tamponları: zıplama 0.1 sn, coyote 0.1 sn, ateş/tekme/kürek 0.1 sn (silah tarafı), kanca bırakınca 0.1 sn sonra yeniden.
Doğrulama: `test_state_fuzz` 20 000 rastgele adımda (girdi, zemin eğimi, duvar, kanca, bar, tırmanma, tekme olayları) dışlayan mod çiftlerinin hiç çakışmadığını ve hızın sınırlı kaldığını denetler; `test_cancel_rules` tablodaki her satırı ayrı denetler. Fuzz testi iki gerçek hata buldu: tırmanırken bara tutunulabiliyordu (oyunda olabiliyordu) ve tırmanma kancayla birlikte açık kalabiliyordu.

## Dövüş (bölüm 4, v0.14.0)
Denetim: geri tepme sadece görüntüde (nişan noktası kaymaz, kamera 14/sn ile toparlanır), silah değiştirme 0.18 sn, ateş/tekme/kürek girdileri 0.1 sn tamponlu, yakın dövüş ve doldurma hareketi kilitlemez, isabet her karede ışınla (tünelleme yok), hasar hesabı tek yerde (`DamageInfo`).
- Ateş elle başlatılan doldurmayı keser (şarjörde mermi varsa); boş şarjör doldurması kesilmez.
- Mermi ömrü silahın menzili kadar (pompalı saçması 60 m'de söner; önceden 3 sn / ~390 m gidiyordu).
- Mermi göz hizasından çıkar (önceden 35 cm önden; gövde yarıçapı 40 cm olduğu için pratikte duvar içinden başlamıyordu, savunma amaçlı).
- Momentum ödülü: kürek ve tekme, hedefe doğru hız 6 m/s'nin üstündeyse daha çok vurur, 26 m/s'de (dash) +%50. Kayarken isabet bonusu (hareket sapmasının ×0.35'i) ile birlikte hızı korumayı ödüllendirir.

## Rakip ve hasar (bölüm 5, v0.15.0)
Oyun 1'e 1 düello: "düşman çeşitleri" yerine tek rakibin adil ve okunur olması hedeflendi. Denetim: algı (farkındalık birikimi, ~200° görüş, ses), nişan (yay + insan benzeri hata, tepki süresi), mermiler görünür ve savuşturulabilir, kafa/gövde ayrı çarpışma şekli, ölüm klibi ve 2.5 sn sonra doğma, zorluk 4 seviye.
- Uyarı: tek atışta kafadan öldüren silahlarla (contender, tüfek, tatar yayı) bot ateşten önce 0.4 sn nişan tutar; bu sürede göz hizasında büyüyen kırmızı parlama görünür. Nişan titremesi uyarıyı sıfırlamaz (sayaç yavaş boşalır), yani uyarı hem görünür hem botu felç etmez. Duman testi: contender'lı bot 15 sn'de 6 atış, hepsi tam parlamadan sonra (iki koşuda aynı).
- Vurulma tepkisi: nişan hasara göre savrulur (gövde 18 → 0.15 m, 70 → 0.58 m, kafa ×1.5), tetik gecikir (0.15–0.4 sn), 50+ hasarda kısa duruş; üst gövdede göğüs/baş vurulma klibi. Tutulan ağır atış bozulur (vurarak uyarıyı kesebilirsin).
- Doğma: rakibin görmediği noktalar arasından en uzak (8 m'den yakın değil); hepsi görünüyorsa en uzak. Görüş hattında doğup anında vurulmak yok.

## Hata avı (v0.15.1)
Kullanıcı raporu: film greni menüyü karartıyor, rakip görünmüyor, yapay zekâ bozuk, tam ekranda görev çubuğu kalıyor.
- Açılışta shader ısınması sırasında oyun durdurulmamıştı ve bot zaten doğmuştu: oyuncu yükleme ekranındayken vuruluyor, düello 0–1 başlıyordu. Bot artık "Fight"a kadar donuk bekler (ölü pozu değil), maç başında iki taraf temiz doğar ve skor sıfırlanır; bot doğduktan sonra 1.2 sn ateş etmez.
- Doğma kuralı (v0.15): yakındaki saklı nokta uzaktaki açık noktaya tercih ediliyordu (Kolezyum'da 17 m). Saklı nokta ancak en uzağın %60'ı kadar uzaksa seçilir.
- Rakip okunurluğu: koyu zırh karanlık Kolezyum'da zemine karışıyordu. Rakip modellerine (bot ve çevrimiçi) kırmızı fresnel kenar parlaması (eklenen geçiş, gölge/ışıktan bağımsız).
- Son işlem katmanı (gren/vinyet) CanvasLayer 0'daydı; aynı katmandaki arayüz öğelerinin üstüne çiziliyordu. Katman -1: sadece 3B görüntüyü işler.
- Tam ekran: ilk açılış tam ekran (exclusive). "Borderless" artık ekranın tamamını kaplayan çerçevesiz pencere (Windows'ta FULLSCREEN modu görev çubuğunu açık bırakabiliyordu).
- Çömelirken göz kapsülle iner (önceden gözler kapsülün üstünde kalıyordu: alçak tavanın üstünü görme, baş isabet kutusu ile göz uyumsuzluğu).
- Fare duyarlılığı sadece nişan yakınlaşmasıyla ölçeklenir (hız FOV'u ve FOV darbeleri duyarlılığı oynatıyordu).
- Kan izi listesinden silinmiş iz çıkarılırken hata (25 sn sonra sönen izler) düzeltildi.
- Salınırken duvara çarpınca yön her karede ters dönüp titriyordu: tek sekme, 0.25 sn bekleme.
- Kaos oyunu (`tests/chaos.gd`): üç haritada iki tohumla 60'ar sn rastgele girdi (bütün tuşlar, silah değişimi) — takılma, dünyadan düşme, NaN hız, 8 sn+ havada kalma yok; en yüksek hız 46 m/s (çakılma).

## Pre-Alpha 16 (v0.16.0) — Tek harita, yeni silahlar, PS1 görünüm
Kullanıcı kararı (2026-12-08): ilk iki harita (Kolezyum, Silo Yard) çıktı; sadece Spillway kaldı. Yeni silah/el paketi, endüstriyel PS1 ortam paketi ve çit paketi oyuna girdi.
- Silahlar (RetroWeaponsPack, ticari kullanım serbest): Service Pistol, Trench SMG (otomatik, 30'luk şarjör), Pump Shotgun (fişek fişek doldurma), Marksman Rifle. Kollar ve silahlar paketin kendi animasyonlarıyla (bekleme, yürüme, koşma, ateş, nişan, doldurma, çekme); üstüne yay fiziği (salınım, iniş, tepme). Revolver, Contender ve tatar yayı çıktı.
- Sesler kullanıcının iki ses paketinden seçildi (`tools/import_sfx.py`): her silahın atışı, mermi çarpması, boş tetik, adım, yumruk, kürek, rakip acı sesi, menü.
- Spillway giydirildi (`tools` yok, kodla yerleşim): beton ve asfalt PS1 dokuları (en yakın komşu süzme), siper kutuları sandık / konteyner / beton bariyer / kum torbası (çarpışma kutuları aynı, oynanış değişmedi), köşelerde varil/palet/jeneratör, teraslarda havalandırma, duvar tepelerinde boru hattı, köprülerde metal çit korkuluk, duvarların ardında fabrika ve soğutma kulesi silüeti.
- Retro piksel süzgeci (Settings → Retro pixel filter: Off / Soft 480p / PS1 360p / Crunchy 240p, varsayılan PS1): iri pikseller, kanal başına 5 bit renk, 4x4 Bayer titreme. Pixel Studio programı bulut ortamında çalışmadığı için görünüm oyun içi gölgelendiriciyle yapıldı.
- Oturaklı hareket: boyun yayları — sert inişte baş öne düşüp yayla toplanır, zıplarken hafif geri atılır, yön değiştirirken yanal ivme gövdeyi yatırır (girdiye bağlı yatış azaltıldı).
- Cascadeur bağlantısı kuruldu (MCP köprüsü: `uvx mcp-proxy --transport streamablehttp http://127.0.0.1:8765/mcp`); rakip animasyon geçiş klipleri sonraki tura kaldı.

## Pre-Alpha 16.1 (v0.16.1) — Hata avı, nişan, parkur haritası
Kullanıcı raporu: hareket ederken ateşte ve isabetlerde ciddi hatalar, ironsight kötü ve isabetsiz. Kullanıcı kararı: animasyon üretilmez (Cascadeur işi iptal), paketin klipleri kullanılır; bozuk nişan klibi varsa kaldırılır.
- Mermi artıya gider: kamera tepme, ivme eğilmesi ve boyun yayıyla eğilirken mermi ham girdi açısına gidiyordu (hareket ederken ve seri atışta artı ile mermi ayrışıyordu). Atış yönüne kameranın eğimi eklenir (sarsıntı titremesi hariç). Botta tepme artık söner.
- Mermi hızları (m/s): tabanca 480, SMG 450, pompalı 420, tüfek 900 (önceden 130–320: 30 m'de koşan rakibe 2 m önden nişan gerekiyordu). Nişanda saçılma ×0.35, nişanda silah salınımı %10'a iner.
- Ironsight: tabanca gezi ortalandı; pompalının nişan klibi sol eli ve dipçiği ekrana yığıyordu, kaldırıldı (bel pozunu ortaya kaydırmak da kolu kameraya soktu): pompalı bel pozunda kalır, nişan tuşu hafif yakınlaştırır ve saçmayı daraltır, artı görünür kalır. SMG ve tüfek paketin klibiyle zaten ortadaydı (ekran görüntüleriyle ölçüldü).
- Spillway parkur katmanı: 10 m'de dış duvarları dolaşan geçit halkası (kuzey/güneyde 3 m atlama boşluğu), halkadan 10 m teraslarına dört köprü, dört köşede sandık-konteyner merdiveni (her basamak zıplayıp tutunarak), kuzeybatı/güneydoğuda konteyner avlusu (ayaklı konteynerin altından kayarak geçiş, koridor duvarına çıkan kule), kanal üstünde 15 m denge kirişi. Sis inceltildi.
- Duman testi: botun hasar ve tüfek kontrolleri 40 sn pencere (erken çıkışlı); 25 sn ara sıra yetmiyordu.
- Temizlik: Kolezyum/Silo dokuları, çıkan silahların sesleri silindi (üreteçler artık yazmaz). Atış sesleri dengelendi (tabanca +4 dB, pompalı -3 dB, tüfek +2 dB).

## Pre-Alpha 17 (v0.17.0) — Silah animasyonları gerçekten oynuyor, sesler, modern retro süzgeç
Kullanıcı isteği: 400+ MB'lık RetroWeaponPack'teki hazır animasyonlar eksiksiz kullanılsın (animasyon üretilmez), doldurmalar kusursuz olsun, PS1 süzgeci daha düzgün ve modern ama retro.
- Kök hata: `tools/retro/convert_anims.gd` her klibe `Animation.optimize(0.01, 0.01, 0.01)` uyguluyordu; üçüncü parametre ondalık hassasiyeti (tamsayı) olduğu için 0'a düşüyor ve bütün anahtarları siliyordu. Pre-Alpha 16'daki kollar her klipte donuk bir pozdu (yalnız silah mekanizması ve kod yayları oynuyordu). Varsayılan `optimize()` ile yeniden üretildi; artık nefes, yürüme, koşu, ateş, çekme, nişan ve doldurmalar paketteki gibi. Testle korunuyor (test_weapon_clips).
- Silah mekanizması klibi (şarjör, sürgü, pompa) kol klibiyle aynı hızda oynar: önceden süreye sığdırılıyordu ve iki klibin uzunluğu farklı olduğundan şarjör eli kaçırıyordu.
- Kamera kemiği: paketin kamerası doldururken ve çekerken birkaç derece döner. Kollar paketin çizdiği çerçevede kalır (dönüşüm iskeletin kol kökündeki uzayına taşındı), oyuncunun bakışı aynı dönüşü %70 alır: doldururken bakış silaha eğilir.
- Kod katmanları yarıya indi (ateş yayı, adım sallanması): tepme ve yürüme artık klipten geliyor, üst üste binmiyor. Çekme klibi kendi akışıyla (0.3–0.45 sn).
- Sesler (audio.zip): atışlar çeşitlemeli (tabanca 6, SMG 4, tüfek 6; yakın atış + dış ortam kuyruğu katmanı), şarjör çıkar/takılır, sürgü/kurma kolu sesleri mekanizma kemiklerinin hareketinden ölçülen anlara yerleştirildi, her atıştan sonra beton üstüne kovan düşme sesi, silah çekerken tutma sesi, boş tetik çeşitlemeli. `Sfx.stream`: ad_v1..ad_vN arasından tekrarsız rastgele.
- Retro süzgeç: her iri piksel kendi alanının 2x2 ortalaması (Godot'nun ekran mip'leri bulanıklaştırılmış olduğundan kullanılmıyor), iri pikseller arası yarım ekran pikseli geçiş: net, hareket ederken kıpırdamayan pikseller. Renk basamağı moda göre (Clean 64, Retro 48, PS1/Crunchy 32), hafif titreme. Seçenekler: Off / Clean 540p / Retro 400p (varsayılan) / PS1 320p / Crunchy 240p. Ekran dokusu artık mip üretmiyor (her kare daha ucuz).
- Pompalının nişanı bel pozunda (artı görünür) kalıyor; tabanca, SMG ve tüfek paketin nişan klibiyle gez-arpacık ortada.
- Classic Weapons Pack v1.4 (yalnız silah modelleri, animasyonsuz) ve hunting_rifle şimdilik kullanılmadı: paketin kol animasyonları RetroWeaponPack silahlarına göre çizilmiş.

## Pre-Alpha 18 (v0.18.0) — Hazır paketler: arayüz, efektler, sesler, metal dokular, kanca
Kullanıcı isteği: ücretsiz, sanatçı yapımı paketler indirilip oyuna taşınsın (animasyon/çizim üretilmez).
- Kenney (CC0, tools/import_kenney.py): 12 yeni nişangâh (varsayılan "Cross"); Sci-Fi UI kiti demir/bronz paletine boyanıp menü düğmelerine, panellere ve sekmelere geçti; altın fare imleci; Kontroller sekmesi tuş ikonlu (Input Prompts); patlama ateş topları + kara duman, tekme tozu, mermi isabetinde parlama yıldızı ve toz bulutu (Particle Pack, Smoke Particles); namlu parlaması paketin parlaması ile Kenney yıldızları arasında değişir.
- Sesler (tools/import_sfx.py, dördüncü kaynak): beton ayak sesi 5 çeşit, yumruk 5 çeşit, menü üzerine gelme/tık/aç-kapa/geri/kaydırıcı sesleri (UiSounds: ağaca giren her düğmeye kendiliğinden bağlanır).
- Dokular (tools/import_itch_textures.py, CC0): geçit ve köprü zeminleri paslı baklava sac (thatguynm Lo-Fi Textures), kiriş ve dikmeler paslı demir, borular çelik (Screaming Brain Studios Tiny Texture Pack 3).
- Kanca ucu: "Grappling Hook" (Leafdroid, Sketchfab, CC BY 4.0) modeli; yoksa eski prizma.
- Çıkan: çizgi roman patlama/duman dokuları ve tools/gen_fx.py.
- İndirildi, sırada: PS1 gece görüşlü asker (Jellypack, CC BY 4.0; kendi 9 klibi yalnız yürüyüş/duruş) rakibe ve bize geçecek, UAL klipleri bake_warrior.py yöntemiyle aktarılacak; balyoz (MaX3Dd, CC BY 4.0) yakın dövüş silahı olacak. Horror Texture Pack .rar (açıcı yok); Melee Horror Weapons Pack'in indirmesi sahibince kapalı. Kenney Retro Textures Fantasy ortaçağ köyü dokuları, endüstriyel haritaya uymadığı için kullanılmadı.

## Pre-Alpha 19 (v0.19.0) — Asker karakter, balyoz, VSSK dürbünlü tüfek
- Karakter: Sci-Fi Warrior yerine PS1 gece görüşlü asker (Jellypack, CC BY 4.0). Kukla, bot, LAN rakibi ve birinci şahıs bacaklar aynı model. Modelin kendi klipleri yalnız yürüyüş/duruş olduğundan 53 UAL klibi gladyatörden dünya uzayında aktarıldı (tools/bake_soldier.py: eller ve ayak denetçileri zincire bağlandı, el dönüşü başparmakla eşlendi, boy 1.8 m, taban y=0, elindeki silah ağları atıldı). Sci-Fi Warrior dosyaları silindi (bake_warrior.py yardımcı kütüphane olarak duruyor).
- Yakın dövüş seçimi (Settings > Gameplay > Melee weapon): Sapper Shovel ya da Sledgehammer (MaX3Dd, CC BY 4.0; 85 hasar, 0.95 sn, daha çok itme). Balyoz küreğin elde kapladığı kutuya hesaplanarak oturtuldu; seçim sonraki doğuşta/maçta geçerli.
- Tüfek: VSSK Vykhlop görünüşü (Sketchfab, Diamonddogkz, Sketchfab Standard; tools/import_vssk.py: 512 px renk dokuları). Paketin Rifle_01 iskeleti ve klipleri aynen çalışır, şarjör ve fişekler Magazine kemiğine bağlı (doldururken elle gider). Nişan alınca HUD dürbünü açılır, silah gizlenir, yakınlaştırma 0.3.

## Pre-Alpha 20 (v0.20.0) — Oyuncu bildirimleri: havada konteyner, silah görüş açısı
- Köşe merdiveninde üstteki açık konteynerin duvara taşan 4.5 m'lik ucu boştaydı (kanaldan bakınca havada asılı duruyordu): altına 3 m'lik sandık yığını kondu. Avludaki üst konteyner de altındakinin üstüne sığacak boya indi. Test: yerden yüksek her kutunun taban köşeleri alttaki bir kutunun üstünde.
- Silah görüş açısı: kollar ve silah artık 72° ile çizilir (önce 62°, silahlar büyük ve ekranın kenarından taşıyordu). Ayarlar > Gameplay > Weapon field of view (55–90°).
- VSSK: dipçikteki parlak mavi etiket ("tablet" gibi görünüyordu) koyu griye çekildi, saydam çıkartmalar kesik saydamlıkla (MASK) korunuyor.

## Pre-Alpha 21 (v0.21.0) — Tarama: hata düzeltmeleri ve optimizasyon
Kullanıcı isteği: oyun baştan sona taransın, her hata düzeltilsin, oyun optimize edilsin; arena dışındaki binalara (SKYLINE) dokunulmasın.
- Yeniden doğuş: haritadan düşünce düşüş hızı sıfırlanmıyordu (doğunca sert iniş sarsıntısı, ses, yavaşlama). Silahlar dolmuyordu, doldurma/bekleme süreleri, kanca ipi ve kamera yayları kalıyordu. `Player.reset_motion()` ve `Weapons.reset()` ikisini de temizler; bot da aynısını kullanır.
- Ölüm: duvar kayma sesi ve tozu ölünce sürüyordu, kanca ipi çizili kalıyordu, savuşturma penceresi açıkken ölünen gövde mermi sektirebiliyordu, süren kürek savuruşu ölümden sonra inebiliyordu. `Weapons.halt()` + `_stop_effects()`.
- "Ölünce 2.5 sn sonra doğ" zamanlayıcısı bu arada maç yeniden başlasa da çalışıyordu: artık geçersiz sayılıyor.
- Manken: üst üste isabetlerde sallanma ve parlama tween'leri birbiriyle kavga ediyordu (titreme); eskisi kesiliyor.
- Kod uyarıları sıfırlandı (gölgelenen adlar, kullanılmayan değişkenler, tamsayı→enum).
- Optimizasyon: harita kurulunca aynı malzemeli kutu/silindir/borular 32 m'lik hücrelerde tek mesh'te, aynı paket parçaları ve 132 çit MultiMesh'te birleşir (görüntü birebir aynı; SKYLINE etiketli, ayrı kalır). Görünen nesne ~1250 → ~480, çizim çağrısı ~520 → ~390. Konumlu sesler havuzdan (her seste düğüm yaratılmaz), mermi izi/kıvılcım/delik mesh'leri paylaşılıyor, delik izi en fazla 48, HUD yazı rengi sadece değişince ayarlanıyor, kanca/tavan sorguları her kare yeni nesne yaratmıyor.

## Pre-Alpha 22 (v0.22.0) — Pompalı nişanı ve saçma, nişan yardımı, bot taktikleri, düşme ayarı
- Pompalı gerçek gez-arpacıkla nişan alır: paketin nişan klibi 30 cm ileri, 5 cm aşağı (önce dipçik ve sol el ekranı kaplıyordu, bu yüzden bel pozunda kalıyordu). Göz namlunun üstünden bakar, arpacık artının hemen altında.
- Saçma: nişanda koni artık %75'e daralıyor (önce %35'e inip tek çizgi gibi gidiyordu). 9 saçma, halka deseni (1 orta + iç halka + dış halka, her atış rastgele dönmüş, hafif titrek), saçma başı 9 hasar. Saçmalar namlu ağzından çıkıp açılan kısa, kalın çizgiler; namludan artıya giden tek iz çizgisi kalktı. Mermilerin görüntüsü artık namlu ağzından başlayıp ilk 0.07 sn'de gerçek yoluna kayar (hepsi).
- Nişan yardımı (Settings > Gameplay > Aim assist, varsayılan 0.25, 0 = kapalı): ateş anında nişan, artıya çok yakın kafa/gövde noktasına doğru bükülür (%100'de 3.5° koni, yakında 0.55 m ıskalama affı); artı hedefin üstündeyken fare dönüşü en fazla %45 yavaşlar. Duvar arkasına çalışmaz, bot kullanmaz.
- Bot: doldururken / mermisi bitince / canı azken rakibin göremediği en yakın noktaya çekilir, doldurmayı siperde bitirip çıkar; rakip doldururken ya da canı azken üstüne gider; uzakta nişan alarak atar (Normal ve üstü). Bot haritadan düşünce sonsuza kadar düşüyordu: artık geri döner.
- Haritadan düşme (Settings > Gameplay > Falling off the map): "Teleport back" (varsayılan) son sağlam zemine (gezinme ağındaki en yakın noktaya) can ve silahlarla döner; "Respawn" doğma noktasında baştan başlar. Bot da aynı ayarı kullanır.
