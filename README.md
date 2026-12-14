# Günlük

Gündelik işleri hızlıca kaydetmek ve takip etmek için Android ve iOS ajandası.

[Proje raporu](docs/PROJE_RAPORU.md) · [Ekran görüntüleri](docs/PROJE_RAPORU.md#5-ekran-görüntüleri)

## Bu sürüm

- Bugün ekranında günün işleri ve günlük alışkanlıklar
- İsteğe bağlı saatle kayıt ekleme, düzenleme, başka bir güne taşıma ve silme
- Tamamlanmamış bir kaydı menüden ertesi güne erteleme
- Tek bir kaydı telefonun takvim düzenleyicisinde açma
- Ajanda ekranında tarihe ve saate göre sıralanmış kayıtlar
- Ajandada başlığa göre arama ve tamamlanma durumu filtresi
- Bugün ekranında önceki günlerden kalan işleri açma
- Alışkanlık ekleme ve her gün ayrı tamamlama
- Kayıtları çevrimdışı olarak cihazda tutan SQLite veritabanı
- Gelecekteki saatli kayıtlar için Android ve iOS telefon bildirimi

Saatli bir kayıt ekledikten sonra Bugün veya Ajanda ekranındaki **Bildirimleri aç** seçeneğiyle izin verebilirsin. Bir kaydı tamamlamak, silmek veya saatini kaldırmak bekleyen bildirimi iptal eder. Tarih ya da saat değişirse bildirim yeni zamana taşınır.

Kaydın menüsündeki **Telefon takvimine ekle** seçeneği, başlığı ve zamanı takvim düzenleyicisinde açar. Saatsiz kayıtlar tüm gün, saatli kayıtlar düzenlenebilir 30 dakikalık etkinlik olarak açılır. Takvim düzenleyicisinde kaydettiğinde ayrı bir etkinlik oluşur.

Android, güç tasarrufu gibi nedenlerle bildirimi seçilen saatten sonra gösterebilir. iOS'ta en yakın 64 bildirim planlanır. Uygulama yeniden açıldığında sıra güncellenir.

## Çalıştırma

Proje dosyaları Flutter 3.50.3 ile oluşturuldu. Flutter SDK ve hedef platformun araçları hazır olduğunda proje kökünde şu komutları çalıştır:

```sh
flutter pub get
flutter devices
flutter run
```

Android için Android SDK Platform 37 ve bağlı bir telefon ya da emülatör gerekir. iOS için macOS, Xcode ve bir iPhone ya da iOS simülatörü gerekir.

## Testler

`flutter test` arama, saat seçici ve takvime gönderilen etkinlik verisini kontrol eder. Android emülatörü açıkken `./tool/test_android.ps1` cihaz testlerini ayrı bir uygulama kimliğiyle çalıştırır. Farklı bir cihaz için `-DeviceId` kullanabilirsin.
