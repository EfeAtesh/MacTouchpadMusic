# Tını

Mac trackpad’iyle tek sesli melodiler çal ve MIDI olarak kaydet. Cody Collier’ın
[NO SPEAKER](https://github.com/os6/nospeaker) projesindeki dokunma ve motor kodundan uyarlandı.

## Başlatma

macOS 14 veya üzeri ve Swift 5.9+ ile `./play.sh` çalıştır.
Sonraki açılışlarda `build/Tını.app` dosyasına çift tıklayabilirsin.

- **Boşluk** trackpad’i açar veya kapatır. İmleç hareketi devam eder.
- **A S D F G H J K L** veya ekrandaki tuşlar Do pentatonik dizisini çalar.
- Parmağını sağa kaydırdıkça nota yükselir. Her yeni notanın şiddetini ilk dokunduğun yükseklik belirler.
- **R** kaydı başlatır ve varsa trackpad’i açar. Tekrar **R** ile durdur.
  En az bir nota varsa dosya otomatik olarak `~/Music/Tını/` altına yazılır.
  Normal çıkışta da açık kayıt kaydedilir. Dosya yazılamazsa kayıt sürer.
- **Finder’da göster** son kaydı açığa çıkarır. MIDI dosyası nota, zamanlama ve şiddet içerir.
  DAW içinde istediğin enstrümanı seçebilirsin. Format 0, 480 PPQ, 120 BPM, serbest zamanlama.

Hoparlör varsayılan çıkıştır. Uyumlu donanımda trackpad motoru bir oktav yukarıdan çalar.
Trackpad için özel MultitouchSupport API’si kullanılır. macOS sürümüne ve donanıma göre
destek değişebilir. Pencere odağı kaybolunca çalma durur, kayıt sayacı devam eder.

## MIDI testi

```sh
mkdir -p build
swiftc MIDI.swift Test.swift -o build/test && build/test
```
