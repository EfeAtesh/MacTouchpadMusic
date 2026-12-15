# Timbre

A SwiftUI instrument for macOS. Play monophonic melodies through the trackpad
motor and save standard MIDI files. Adapted from Cody Collier’s
[NO SPEAKER](https://github.com/os6/nospeaker).

## Run

Run `./play.sh` with Swift 5.9+ on macOS 14 or later. After building, open
`build/Timbre.app` directly. English is the default. Select **Türkçe** in
the language menu to switch to Turkish. The app remembers your choice.

## Play

- **Trackpad XY** maps horizontal position to pitch, vertical position to
  vibrato depth and contact area to intensity. Space pauses or resumes input.
  Pointer movement remains active. Losing focus pauses the pad.
- **Keyboard** accepts clicks or the following keys. The lower row plays
  one octave below the corresponding upper key. Ş also plays the semicolon note.

| Key | A | S | D | F | G | H | J | K | L | ; |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Note | G5 | A5 | B5 | C6 | E6 | F6 | G6 | A6 | B6 | C7 |
| Key | Z | X | C | V | B | N | M | Ö | Ç | . |
| Note | G4 | A4 | B4 | C5 | E5 | F5 | G5 | A5 | B5 | C6 |

Trackpad support depends on the private MultitouchSupport framework and compatible
hardware. Keyboard MIDI recording remains available without a motor.

## Change note names

Open **Note names** (**Nota adları**) in the top bar. Choose a naming
system independently of the interface language. The keyboard, XY surface,
live pitch, range and tuning editor update together.

| Display | Z key | B flat | C key | Highest default note |
| --- | --- | --- | --- | --- |
| Letters (default) | G4 | A♯4 | B4 | C7 |
| Do Re Mi | Sol4 | La♯4 | Si4 | Do7 |
| German (H) | G4 | B4 | H4 | C7 |
| MIDI numbers | 67 | 70 | 71 | 96 |

The examples use the original tuning and middle C = C4. To match another
app, choose **Note names → Middle C** (**Nota adları → Orta Do**) and select
C3, C4 or C5. For example, selecting C3 displays the default G4–C7 range
as G3–C6. MIDI numbers stay fixed, with middle C always shown as 60.

Timbre remembers both choices. Changing the labels leaves the frequencies,
physical key bindings and recorded MIDI unchanged. For custom frequencies,
the label shows the nearest note.

## Tune individual keys

Select **Keyboard → Tune keys** while recording is stopped. Enter Hz values
using a decimal point or comma. Save to keep the settings across launches.
Reset a single key with its arrow or choose **Reset all**, then save.
Trackpad XY retains its original scale.

The editor uses 391.99–2093.01 Hz, the existing G4–C7 span rounded outwards.
This is an application limit. [Apple’s public trackpad API](https://developer.apple.com/documentation/appkit/nshapticfeedbackmanager)
provides feedback patterns without a published Hz range. Custom frequencies
use a private API and actual output may vary by hardware.
MIDI uses the nearest note and pitch bend with a ±2 semitone range.

## Record

Press **⌘R** to start and again to save in `~/Music/Timbre/Recordings/`.
Use **Show in Finder** to reveal the file. Empty takes are skipped. Quitting
normally saves the active take. Recording continues if saving fails.

MIDI format 0 uses 480 PPQ at 120 BPM without quantization. Set the receiving
instrument to ±2 semitones for vibrato. The live glide between notes is omitted.

## Test

```sh
mkdir -p build
swiftc Language.swift Instrument.swift Trackpad.swift MIDI.swift Test.swift -o build/test && build/test
```
