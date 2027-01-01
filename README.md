# Format Sonrası

Formattan sonra Windows'u toparlayan paket: güncellemeler, sürücüler, oyun dosyaları, Windows ayarları. Windows 10/11, 64 bit.

[![ZIP'i indir](https://img.shields.io/badge/ZIP%27%C4%B0%20%C4%B0ND%C4%B0R-2ea44f?style=for-the-badge&logo=github&logoColor=white)](https://github.com/ahmetfatihilhan/format-sonrasi/releases/latest/download/Format-Sonrasi.zip)

Düğmeye bas, zip doğrudan iner.

## Kullanım

1. Zip'e sağ tıkla, **Tümünü ayıkla** de. Zip'in içinden açma, çalışmaz.
2. İstediğin düğmeye çift tıkla, Windows sorunca **Evet**'e bas.
3. 1-4 arası düğmeler önce ne yapacağını yazar, **E** demeden başlamaz. Hepsine basmak zorunda değilsin.

## Düğmeler

| Düğme | Ne yapar |
|---|---|
| **1 - Kontrol Et ve Guncelle** | Bilgisayarın durumunu gösterir. Windows'u ve programları günceller. Ekran kartını, işlemciyi ve anakartı tanıyıp sürücüsünü üreticisinden ya da Windows Update'ten alır. Sorup markanın uygulamasını da kurar. |
| **2 - Oyun Dosyalarini Kur** | Visual C++, .NET ve eski DirectX. "dll eksik" hataları içindir, FPS artırmaz. |
| **3 - Windows Ayarlari** | **Masaüstü bilgisayar içindir, dizüstünde yapma.** Animasyonları, saydamlığı ve aramada interneti kapatır, ekranı en yüksek Hz'e alır, Windows 11'de Başlat'ı sadeleştirir. |
| **4 - Ayarlari Geri Al** | 3'ün yaptıklarını eski haline döndürür. |
| **5 - Programlari Kur** | Program seçme sitesini açar ([openwin](https://fsamod.github.io/openwin/), bize ait değil). Kendiliğinden bir şey kurmaz. |

İsteğe bağlı iki klasör daha var: **Office Kurulum** (Microsoft'un sunucusundan kurar, lisans içermez, etkinleştirme yapmaz) ve **Sifresiz Giris** (açılışta şifre sormaz, bilgisayarı açan herkes dosyalarına girebilir).

## Hangi parçada ne oluyor?

- **NVIDIA GeForce:** sürücüyü kendisi kurar.
- **AMD:** AMD'nin kurucusunu açar, Install'a sen basarsın.
- **Intel:** Intel'in sürücü yardımcısını kurar, eksikleri o gösterir.
- **Anakart / dizüstü:** ses, internet, Wi-Fi ve Bluetooth'un eksik sürücüsünü Windows Update'te varsa kurar.
- **BIOS:** sürümünü gösterir, güncellemez. ASUS anakart, Lenovo, Dell ve bazı HP'lerde yenisi var mı yazar.

## İçinde ne var?

Zip'in içinde hazır program yok. Programlar Microsoft'tan, üreticilerden ve winget'ten iner. 2 numaranın dosyaları Microsoft'un sitesinden iner, SHA-256 ve Microsoft imzasıyla kontrol edilir. Yapılan her şey [dosyalar/guncelle.ps1](dosyalar/guncelle.ps1) ve [dosyalar/ayar.ps1](dosyalar/ayar.ps1) içinde okunabilir.

## Bil

- Önce işini kaydet, dizüstünü şarja tak, internete bağlı ol.
- Her donanımda denenmedi. Şirket ya da okul bilgisayarında kullanma.
- 1 numarayı kullanırken Windows güncellemelerinin, sürücülerin ve programların kullanım şartlarını kabul etmiş olursun.
- Microsoft, NVIDIA, AMD, Intel ve diğer markalarla bağlantımız yok.