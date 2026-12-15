# Timbre

Play a melody through a Mac’s Force Touch trackpad motor, record it as MIDI,
then open the file and play it back through the same motor. Timbre is a
SwiftUI app with English and Turkish controls. It uses no speaker output.

![SwiftUI preview of the XY surface playing E6](docs/trackpad.png)

## Quick start

Build with Xcode 26 or Command Line Tools with the macOS 26 SDK. The SDK is
needed to compile the glass effect. The app can run on older systems using
the fallback appearance. This build was developed on macOS 15.8.1.

```sh
./play.sh
```

To build without launching, use `./build.sh`. Open `build/Timbre.app` for
subsequent sessions. The build script signs the app locally.

1. Select **Keyboard** and click a key, or use **Trackpad XY** and slide one finger.
2. Press **⌘R** to record. Play a few notes and press **⌘R** again.
3. Press **▶** beside the file name to hear the take. Choose **Open MIDI** to load an earlier recording.
4. Try **Scale → China · 中国 → Gong 宫**, then **Note names → 简谱 · Jianpu**.
   Change **Root** to D. The sound moves with the tonic and D becomes degree 1.

## Controls

| English | Türkçe | Action |
| --- | --- | --- |
| Trackpad XY | Trackpad XY | Move right for higher notes, up for deeper vibrato. Contact area affects intensity. |
| Space | Boşluk | Pause or resume live XY input. The pointer still moves. |
| Keyboard | Klavye | Play the two rows using physical keys or mouse presses. |
| Record / Stop · ⌘R | Kayıt / Durdur · ⌘R | Start a take or save it. R alone does not record. |
| Open MIDI | MIDI aç | Choose a MIDI file. Playback starts automatically when the motor is available. |
| ▶ / ⏸ / ■ | ▶ / ⏸ / ■ | Play, pause, resume or stop. The bar shows playback progress. |
| Show in Finder | Finder’da göster | Reveal the last saved take. |
| Scale / Root | Dizi / Karar sesi | Pick a scale and transpose its tonic. |
| Note names | Nota adları | Change notation and the middle C convention. |
| Tune keys | Tuşları ayarla | Set individual frequencies in Original keyboard mode. |
| Liquid Glass | Liquid Glass | Switch between the dark surface and glass. |

Choose **English** or **Türkçe** in the top bar. The app remembers the language,
appearance, scale, root, custom intervals, individual key tunings and notation.
On macOS 26 and later the glass switch uses [SwiftUI Liquid Glass](https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)).
Earlier systems show **Liquid Glass · Frosted** using a translucent SwiftUI material.

## Trackpad and keyboard

The XY surface shows ten pitch zones, the touch position, normalized X/Y
coordinates and frequency. A colored ribbon responds to your touch and
to MIDI playback. It illustrates motion rather than measuring the motor.
The active note lights up even when macOS Reduce Motion is enabled.
When paused, the surface shows the playable range and a still ribbon. Vibrato runs at 6 Hz with a depth of 0.05–0.5
semitones. Sliding between zones produces a short glide. Leaving the window
disarms live XY input. The recording clock keeps running.

The keyboard follows **physical key positions**. The displayed keycaps update
when macOS changes its active keyboard layout. If macOS cannot supply a
Unicode layout, the labels fall back to US QWERTY. Input methods may use
their underlying hardware layout. The on-screen keys work independently.

| Example layout | Upper row | Lower row |
| --- | --- | --- |
| US QWERTY | `A S D F G H J K L ;` | `Z X C V B N M , . /` |
| Turkish Q | `A S D F G H J K L Ş` | `Z X C V B N M Ö Ç .` |
| French AZERTY | `Q S D F G H J K L M` | `W X C V B N , ; : !` |
| Original pitches | G5 A5 B5 C6 E6 F6 G6 A6 B6 C7 | G4 A4 B4 C5 E5 F5 G5 A5 B5 C6 |

In **Original**, the lower row starts one octave below the upper row. The
XY surface keeps its separate original tuning. Scale presets replace both
rows and the XY zones without overwriting custom Hz settings. Timbre fits
the selected scale into G4–C7. The lower row starts at the lowest available
degree. The upper row and XY use the higher ten positions. Rows can overlap
for scales with few degrees.

## Note names around the world

**Note names** changes only the labels. The same pitches keep their frequencies
and MIDI numbers. The examples show C, D, E and B with C as the tonic.

| System | Example |
| --- | --- |
| Letters | C D E B |
| Fixed Do | Do Re Mi Si |
| German | C D E H (B means B flat) |
| Chinese Jianpu · 简谱 | 1 2 3 7 |
| Indian Sargam · सरगम | Sa Re Ga Ni |
| Japanese | ハ ニ ホ ロ |
| Korean | 다 라 마 나 |
| Cyrillic | До Ре Ми Си |
| Arabic | دو ري مي سي |
| Persian | دو ر می سی |
| MIDI numbers | 60 62 64 71 |

Jianpu and Sargam follow the selected root. Jianpu uses dots above or below
the degree for octave shifts. In Sargam, re, ga, dha and ni indicate lowered
degrees, ma is natural and Ma is raised. These are compact on-screen labels.
**Note names → Middle C** lets you select C3, C4 or C5. MIDI numbers and
Jianpu dots are independent of this setting. The default range G4–C7 is
Sol4–Do7 in fixed Do and 67–96 in MIDI. Microtonal pitches display the
nearest note alongside the frequency.

## Scales and modes

Choose a family under **Scale**, then a preset. **Root** offers all 12 pitch
classes. Select **Original** to return to the original XY and saved keyboard
tunings. The following 45 presets are starting points for exploring intervals.
A scale alone cannot capture a makam’s seyir, a raga’s melodic rules, or
regional intonation. Some presets share pitch sets. Microtonal steps use
fixed cent approximations. Full definitions are in [Scales.swift](Scales.swift).

| Family | Presets |
| --- | --- |
| Türkiye | Hicaz, Hicazkâr, Nihavend, Uşşak, Hüseyni, Rast |
| Arab | Hijaz, Nahawand, Kurd, Bayati, Rast |
| Iran | Shur |
| China | Gong 宫, Shang 商, Jue 角, Zhi 徵, Yu 羽 |
| Japan | Hirajoshi, Insen, Iwato, Yo |
| India | Bhairav, Bhairavi, Bhupali, Yaman, Kafi, Malkauns |
| Ethiopia | Tizita major, Tizita minor |
| Europe | Hungarian minor, Romanian minor |
| Blues & Jazz | Minor blues, Major blues, Bebop dominant |
| Diatonic | Ionian, Dorian, Phrygian, Lydian, Mixolydian, Aeolian, Locrian |
| Other | Chromatic, Whole tone, Harmonic minor, Melodic minor |

For further context, see [Maqam World](https://www.maqamworld.com/en/maqam.php),
[Shur and its variable pitches](https://worldscalesatlas.com/scales/shur/),
[Japanese pentatonic scales](https://armonai.app/en/lessons/japanese-pentatonic-scales),
[Jianpu for guzheng](https://www.zhonghongguzheng.com/en/news/detail/64)
and [Ethiopian music modes](https://music-of-ethiopia.pubpub.org/pub/v1v1u0fy/release/1).

### Make a scale

Select **Scale → Custom scale…**. Enter 5–24 strictly increasing whole numbers
starting at 0 and ending below 1200. Separate them with spaces or commas.
A semitone is 100 cents. The octave repeats automatically.

- `0 200 400 700 900` gives a major pentatonic scale.
- `0 200 350 500 700 900 1050` includes two half-flat degrees.

Choose **Apply**. Timbre remembers one custom definition. Reopening the
editor lets you revise it. **Cancel** leaves the definition unchanged.

### Tune individual keys

While stopped, choose **Scale → Original → Keyboard** and click **Tune keys**.
Enter Hz values using a decimal point or comma. The editor shows each nearest
note. Reset a single key with its arrow or use **Reset all**. Click **Save**
to keep the changes or **Cancel** to discard them.

The editor limits input to 391.99–2093.01 Hz, the original G4–C7 span rounded
outwards. This is an app limit. [Apple’s public trackpad API](https://developer.apple.com/documentation/appkit/nshapticfeedbackmanager)
offers feedback patterns without a published frequency range.

## MIDI recording and playback

Recordings are saved in `~/Music/Timbre/Recordings/` with timestamped English
filenames. Empty takes are skipped. Normal quit saves an active take. If a
write fails, recording continues so you can retry. Existing files stay where
they are, including older takes in `~/Music/Tını/` if present.

**Open MIDI** starts in the recording directory when available. You can browse
elsewhere for standard MIDI files up to 16 MiB. The player reads note timing,
tempo, velocity and pitch bends. It displays the current pitch and frequency.
Stop playback before recording or changing scales. Press Space to rearm XY
after playback. The player keeps the file’s pitches regardless of the selected scale.

- Recordings use MIDI format 0, 480 PPQ and 120 BPM, with unquantized timing.
- Use **±2 semitones** for pitch bend in your DAW. Timbre encodes custom
  frequencies, microtonal intervals and vibrato this way. The short XY glide
  is only heard live.
- One motor plays one note at a time. The latest active note takes priority
  for overlapping events. Notes outside G4–C7 shift by octaves into range.
  Instrument patches, pedal messages and other controllers are ignored.
- The app reads MIDI events without routing sound to speakers. An unavailable
  motor disables playback. Keyboard recording still works.

## Hardware and testing

Timbre uses the private MultitouchSupport framework. Motor and contact access
depend on macOS and hardware. Frequencies are requested values. Actual
vibration and perceived pitch may vary. Start with a short take.

Run `./test.sh` for scale and notation checks, keyboard positions, tuning
validation, XY mapping, MIDI export and playback timing. Tests use generated
MIDI data and do not actuate the motor.

Adapted from Cody Collier’s [NO SPEAKER](https://github.com/os6/nospeaker).
See [LICENSE](LICENSE).
