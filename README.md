<p align="center"><img src="docs/icon.png" width="112" alt="WakeBeam icon"></p>
<h1 align="center">WakeBeam</h1>
<p align="center">Wake-on-LAN for iPhone · iPhone için Wake-on-LAN</p>
<p align="center"><a href="https://apps.apple.com/app/id6842395759"><b>Download on the App Store</b></a></p>
<p align="center"><a href="#english">English</a> · <a href="#türkçe">Türkçe</a></p>

<p align="center">
  <img src="docs/devices.png" width="200" alt="Devices">
  <img src="docs/discover.png" width="200" alt="Discover">
  <img src="docs/detail.png" width="200" alt="Device detail">
  <img src="docs/dark.png" width="200" alt="Dark mode">
</p>

---

## English

WakeBeam is an iPhone app that turns on computers on your network by sending a Wake-on-LAN magic packet, then checks whether the computer really woke up.

**App Store:** WakeBeam is available on the App Store: <https://apps.apple.com/app/id6842395759>. Support page and privacy policy: <https://orcun9988.github.io/wakebeam/>

### What the app does

- One-tap wake for PCs, NAS devices and servers, with groups and "wake all"
- Shows which devices are on, and confirms a wake with the time it took
- Scans the local network; fills in MAC address and manufacturer when a device reveals them
- Add a device by hand, by pasting, by scanning a QR code or by reading a label with the camera
- Wake over the Internet, SecureOn password, custom port and broadcast address
- Home Screen and Lock Screen widgets, Siri and Shortcuts, scheduled reminders, history
- Light and dark mode; English, Türkçe, Deutsch, Français, Español, Italiano, Português, Русский

### What is in this repository

This is the **skeleton of the project, not the full app**. It contains the foundation the app is built on:

| Path | Contents |
|---|---|
| `Sources/WakeCore` | Magic packet builder (incl. SecureOn), MAC address parsing, IPv4/subnet maths, active interface lookup, wake target planning and the UDP sender |
| `Tests/WakeCoreTests` | Unit tests for all of the above, including an end-to-end loopback send |
| `AppSkeleton` | A one-screen SwiftUI sample using the app's theme and components: add a device, tap to wake |
| `docs` | Screenshots and icon |

Not included: network discovery, status probing and wake verification, persistence, widgets, Shortcuts, schedules, ads, localisation files, signing and release tooling. No API keys, account identifiers or personal data are part of this repository.

### Run the tests

```bash
swift test
```

Requires Xcode 15 or later (Swift 5.9). `AppSkeleton` is reference code: to try it, create an iOS 17 app target in Xcode, add this package as a dependency and drop the four files in.

### Notes for anyone building a Wake-on-LAN app on iOS

- Sending UDP broadcast on a real device needs the `com.apple.developer.networking.multicast` entitlement, which Apple grants on request. Without it `sendto()` fails; the simulator does not enforce this.
- iOS does not let apps read the ARP table, so the MAC addresses of other devices cannot be looked up directly.
- The app must declare `NSLocalNetworkUsageDescription`.

### License

Source-available, **all rights reserved**. You may read the code; using, modifying or redistributing it without written permission is not allowed. See [LICENSE](LICENSE).

---

## Türkçe

WakeBeam, ağınızdaki bilgisayarları Wake-on-LAN sihirli paketi göndererek açan ve bilgisayarın gerçekten açılıp açılmadığını denetleyen bir iPhone uygulamasıdır.

**App Store:** WakeBeam, App Store'da yayında: <https://apps.apple.com/app/id6842395759>. Destek sayfası ve gizlilik politikası: <https://orcun9988.github.io/wakebeam/>

### Uygulama ne yapar

- PC, NAS ve sunucuları tek dokunuşla uyandırma; gruplar ve "tümünü uyandır"
- Hangi cihazın açık olduğunu gösterme, uyandırmayı geçen süreyle birlikte doğrulama
- Yerel ağı tarama; cihaz kendisi bildirdiğinde MAC adresi ve üreticiyi doldurma
- Cihazı elle, yapıştırarak, QR kodla veya kamerayla etiketten okuyarak ekleme
- İnternet üzerinden uyandırma, SecureOn parolası, özel port ve yayın adresi
- Ana Ekran ve Kilit Ekranı widget'ları, Siri ve Kısayollar, zamanlanmış hatırlatmalar, geçmiş
- Açık ve koyu tema; Türkçe, English, Deutsch, Français, Español, Italiano, Português, Русский

### Bu depoda ne var

Burası **projenin iskeletidir, uygulamanın tamamı değildir**. Uygulamanın üzerine kurulduğu temeli içerir:

| Yol | İçerik |
|---|---|
| `Sources/WakeCore` | Sihirli paket üretimi (SecureOn dahil), MAC adresi ayrıştırma, IPv4/alt ağ hesapları, etkin ağ arayüzünü bulma, uyandırma hedeflerinin planlanması ve UDP gönderici |
| `Tests/WakeCoreTests` | Yukarıdakilerin birim testleri; uçtan uca yerel gönderim testi dahil |
| `AppSkeleton` | Uygulamanın teması ve bileşenleriyle tek ekranlık SwiftUI örneği: cihaz ekle, dokunup uyandır |
| `docs` | Ekran görüntüleri ve simge |

Dahil olmayanlar: ağ keşfi, durum yoklama ve uyandırma doğrulaması, veri saklama, widget'lar, Kısayollar, zamanlamalar, reklamlar, çeviri dosyaları, imzalama ve yayın araçları. Bu depoda hiçbir API anahtarı, hesap kimliği veya kişisel veri yoktur.

### Testleri çalıştırma

```bash
swift test
```

Xcode 15 veya üzeri (Swift 5.9) gerekir. `AppSkeleton` başvuru kodudur: denemek için Xcode'da iOS 17 hedefli bir uygulama oluşturun, bu paketi bağımlılık olarak ekleyin ve dört dosyayı projeye atın.

### iOS'ta Wake-on-LAN uygulaması yazacaklara notlar

- Gerçek cihazda UDP yayın (broadcast) paketi göndermek için Apple'dan başvuruyla alınan `com.apple.developer.networking.multicast` yetkisi gerekir. Yetki olmadan `sendto()` başarısız olur; simülatör bunu denetlemez.
- iOS, uygulamaların ARP tablosunu okumasına izin vermez; başka cihazların MAC adresi doğrudan sorgulanamaz.
- Uygulama `NSLocalNetworkUsageDescription` tanımlamak zorundadır.

### Lisans

Kaynağı görülebilir, **tüm hakları saklıdır**. Kodu okuyabilirsiniz; yazılı izin olmadan kullanmak, değiştirmek veya yeniden dağıtmak yasaktır. Ayrıntı: [LICENSE](LICENSE).

© 2026 Orçun Özer
