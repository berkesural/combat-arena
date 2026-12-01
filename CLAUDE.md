# Proje kuralları (Combat Arena)

- Kullanıcı kod yazmaz; kullanıcıyla Türkçe konuşulur ("moruq"), ama OYUNUN İÇİNDEKİ TÜM METİNLER İNGİLİZCE.
- Tasarım: `docs/superpowers/specs/2026-12-01-combat-arena-design.md`, plan: `docs/superpowers/plans/`, yol haritası: `docs/yol-haritasi.md`, notlar: `docs/tasarim.md`.
- Godot 4.7.2, GDScript. Yerelde Godot yok: test, duman testi, ekran görüntüsü ve Windows derlemesi GitHub Actions'ta (`.github/workflows/ci.yml`).
- Büyük değişikliklerden önce `yedek/<tarih>-<konu>` dalı açılıp push edilir (etiket push etmeye proxy izin vermiyor).
- Değişiklik sonrası CI'ın geçtiğini kontrol et (`gh run list`, `gh run view --log-failed`). Uzun logları okuma, sadece hata satırlarını.
- Windows derlemesi her `main` push'unda "son-surum" sürümüne yüklenir.
- Görsel kontrol: CI ekran görüntülerini `ekran-goruntuleri` dalına koyar. Akış `scripts/smoke_test.gd` içindeki `screenshots()`.
- Dokular ve sesler `tools/` içindeki Python betikleriyle üretilir; değiştirince yeniden çalıştırıp çıktıları da commit et.
- Kod çizimi serbest (geometri, doku); karakter/model çizmek yok: modeller kullanıcıdan ya da onaylı CC0 paketlerden gelir.

## Harcama kuralı (kullanıcının kalıcı kararı)
- Claude kullanım limiti, Meshy kredisi ve GitHub Actions dakikası kullanıcının hesabından gider: hepsini idareli kullan.
- Değişiklikleri topla, küçük düzeltmeler için ayrı push atma. Sadece belge/kural değişikliği içeren commit'lere `[skip ci]` ekle.
- Ekran görüntüsü ve log kontrolünü sadece gerektiğinde yap; uzun çıktıları okuma.
- Kullanıcının onaylamadığı büyük işlere girme; Meshy gibi kredi harcayan her işten önce sor.
