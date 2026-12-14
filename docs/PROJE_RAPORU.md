# Günlük Proje Raporu

| Alan | Bilgi |
| --- | --- |
| Proje | Günlük |
| Sürüm | 0.5.0 |
| Rapor tarihi | 14 Aralık 2026 |
| Geliştirme ortamı | Flutter 3.50.3 ve Dart 3.14.3 |
| Hedef platformlar | Android ve iOS |
| Cihaz doğrulaması | Android 17 emülatörü, API 37 |

## 1. Projenin amacı

Günlük, gündelik işleri ve alışkanlıkları aynı yerde takip etmek için geliştirilen bir mobil ajandadır. Kullanıcı hızlıca başlık girip bir kayıt oluşturabilir. Tarih değiştirilebilir ve saat isteğe bağlıdır. Uygulama hesap açmayı gerektirmez ve kayıtları çevrimdışı olarak cihazda tutar.

## 2. Ekranlar ve kullanım

| Ekran | Yapılabilen işlemler |
| --- | --- |
| **Bugün** | Günün kayıtlarını ve alışkanlıklarını görme, tamamlandı işaretleme ve önceki günlerden kalan işleri açma |
| **Ajanda** | Kayıtları tarihe ve saate göre inceleme, başlıkta arama ve Tümü / Bekleyen / Tamamlanan filtrelerini kullanma |
| **Alışkanlıklar** | Alışkanlık ekleme, günün durumunu işaretleme ve alışkanlık silme |
| **Kayıt formu** | Tarih seçme, saati ve dakikayı ayrı sütunlarda kaydırarak ayarlama, saati kaldırma ve kaydı düzenleme |

Kullanıcı, kayıt menüsünden tamamlanmamış bir işi erteleyebilir veya kaydı telefonun takvim düzenleyicisinde açabilir. Takvimde değişiklik yapmak ve etkinliği kaydetmek kullanıcının onayına bağlıdır. Saatli kayıtlar için varsayılan etkinlik süresi 30 dakikadır. Saatsiz kayıtlar tüm gün etkinliği olarak açılır.

Bildirim izni açıldığında gelecekteki saatli kayıtlar telefon bildirimi olarak planlanır. Tarih veya saat değiştiğinde bekleyen bildirim güncellenir. Kaydı tamamlamak, silmek ya da saatini kaldırmak bekleyen bildirimi iptal eder.

## 3. Teknik yapı

| Bileşen | Görevi |
| --- | --- |
| [Arayüz ve ana akış](../lib/main.dart) | Flutter ekranları, gezinme, arama ve filtreler |
| [Kayıt formu](../lib/entry_dialog.dart) ve [saat seçici](../lib/time_wheel_sheet.dart) | Başlık ve tarih girişi, 24 saat ve 60 dakika üzerinden seçim |
| [Yerel veri katmanı](../lib/agenda_store.dart) | Ajanda ve alışkanlıkları SQLite ile saklama |
| [Bildirim servisi](../lib/reminder_service.dart) | Yerel bildirimleri cihazın saat diliminde planlama ve güncelleme |
| [Takvim bağlantısı](../lib/phone_calendar.dart) | Flutter platform kanalı üzerinden Android takvim düzenleyicisini veya iOS EventKit düzenleyicisini açma |

Veritabanındaki `agenda` tablosu başlığı, tarihi, gece yarısından itibaren dakika olarak saati ve tamamlanma durumunu tutar. `habits` tablosu alışkanlığın başlığını ve son tamamlandığı günü tutar.

Arayüzde `material_ui` ve `cupertino_ui`, yerel kayıt için `sqflite`, bildirimler ve saat dilimi için `flutter_local_notifications`, `flutter_timezone` ve `timezone` kullanıldı.

## 4. Test sonuçları

| Kontrol | Sonuç |
| --- | --- |
| Flutter statik analizi | Sorun bulunmadı. |
| Flutter testleri | **8 test geçti.** Türkçe karakterlerle arama, durum filtresi, dakika seçimi ve takvime gönderilen etkinlik verisi kontrol edildi. |
| Android cihaz testleri | **3 test geçti.** Kayıt oluşturma, düzenleme, erteleme ve silme; alışkanlık durumunun yeniden açılışta saklanması; bildirimin planlanması, yeniden planlanması ve iptali kontrol edildi. |
| Android derleme ve açılış | Debug APK derlendi, Android emülatörüne kuruldu ve açıldı. |

Android testleri ayrı bir uygulama kimliğinde çalıştırıldı. Cihaz testleri bildirim planını kontrol etti. Bildirimin fiziksel telefondaki teslim zamanı ölçülmedi. iOS kaynakları projede yer alıyor. iPhone üzerinde derleme ve çalıştırma bu ortamda doğrulanmadı.

## 5. Ekran görüntüleri

Görseller, Günlük 0.5.0’ın Android emülatöründe çalıştırıldığı oturumdan alındı.

| Bugün | Saat ve dakika seçimi |
| --- | --- |
| <img src="screenshots/bugun.png" alt="Günlük Bugün ekranı" width="240"> | <img src="screenshots/saat-secici.png" alt="Günlük kaydırmalı saat ve dakika seçici" width="240"> |

## 6. Çalıştırma

Flutter SDK ve hedef platformun geliştirme araçları hazır olduğunda, proje klasöründe şu komutlar çalıştırılır:

```sh
flutter pub get
flutter devices
flutter run
```

Platforma özel kurulum ve test komutları [README](../README.md) dosyasında yer alır.
