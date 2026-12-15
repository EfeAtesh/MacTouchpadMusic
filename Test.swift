import AVFoundation

@main struct Test {
    static func main() throws {
        for (i, key) in "zxcvbnmöç.".enumerated() {
            precondition(Keyboard.index(key) == i+10)
            precondition(Keyboard.pitches[i+10] + 12 == Keyboard.pitches[i])

        }
        precondition(Position.pitches.map { Notation.letters.label($0) } == ["G5","A5","B5","C6","E6","F6","G6","A6","B6","C7"])
        precondition(Notation.solfege.label(67) == "Sol4" && Notation.solfege.label(96) == "Do7")
        precondition(Notation.german.label(70) == "B4" && Notation.german.label(71) == "H4")
        precondition(Notation.solfege.label(60,middleC:3) == "Do3")
        precondition(Notation.letters.label(60,middleC:5) == "C5")
        for pitch in UInt8(0)...127 {
            precondition(Notation.midi.label(pitch,middleC:3) == String(pitch))
        }
        precondition(Language.en.count(1) == "1 note" && Language.tr.count(2) == "2 nota")
        precondition(Status.recording.label(.en) == "Recording MIDI")
        precondition(Status.recording.label(.tr) == "MIDI kaydediliyor")
        precondition(Tuning.defaults.count == 20 && Tuning.defaults.allSatisfy(Tuning.range.contains))
        precondition(Tuning.parse("432,25") == 432.25 && Tuning.parse("432.25") == 432.25)
        for invalid in ["391.98", "2093.02", "NaN", "inf", "", "-1"] {
            precondition(Tuning.parse(invalid) == nil)
        }
        let suite = "TimbreTests." + UUID().uuidString
        let store = UserDefaults(suiteName:suite)!
        defer { store.removePersistentDomain(forName:suite) }
        var custom = Tuning.defaults
        custom[19] = 432
        store.set(custom,forKey:Tuning.storage)
        precondition(Tuning.load(store) == custom)
        store.set([0.0],forKey:Tuning.storage)
        precondition(Tuning.load(store) == Tuning.defaults)
        var tuned = Take(start:0)
        tuned.change(Tuning.pitch(432),velocity:99,at:0)
        tuned.bend(Tuning.offset(432),at:0)
        let bytes = Array(tuned.file(at:1))
        let event = bytes.dropFirst(22).firstIndex(of:0xe0)!
        let bend = Double(Int(bytes[event+1]) + 128*Int(bytes[event+2]) - 8192)/4096
        precondition(Tuning.pitch(432) == 69 && abs(440 * pow(2,bend/12)-432) < 0.01)
        let low = Position(Contact(down:true,x:0,y:0,size:0))!
        let high = Position(Contact(down:true,x:1,y:1,size:1))!
        precondition(Position(Contact()) == nil)
        precondition(low.index == 0 && high.index == 9)
        precondition(low.level == 0.5 && high.level == 1)
        precondition(abs(low.vibrato(age:1/24) - 0.05) < 1e-6)
        precondition(abs(high.vibrato(age:1/24) - 0.5) < 1e-6)
        var take = Take(start: 10)
        take.change(60,velocity:75,at:10.25)
        take.change(60,velocity:90,at:10.3)
        take.bend(high.vibrato(age:1/24),at:10.5)
        take.change(64,velocity:110,at:10.75)
        take.change(nil,velocity:0,at:11)
        take.change(69,velocity:127,at:11.5)
        let data = take.file(at:12)
        precondition(data.range(of:Data([0xe0,0,80])) != nil)
        precondition(data.range(of:Data([0x80,60,0,0,0xe0,0,64])) != nil)
        let seq = AVAudioSequencer(audioEngine:AVAudioEngine())
        try seq.load(from:data,options:[])
        precondition(seq.tracks.count == 1)
        let expected: [(UInt8,UInt8,Double,Double)] = [(60,75,0.5,1),(64,110,1.5,0.5),(69,127,3,1)]
        var i = 0
        seq.tracks[0].enumerateEvents(in: AVMakeBeatRange(0,10)) { event, stamp, _ in
            if let note = event as? AVMIDINoteEvent {
                let (pitch,v,t,d) = expected[i]
                precondition(note.key == pitch && note.velocity == v)
                precondition(abs(stamp.pointee-t)<0.001 && abs(note.duration-d)<0.001)
                i += 1
            }
        }
        precondition(i == 3 && take.count == 3)
        print("Notation, tuning, keyboard, languages, XY, vibrato and MIDI round trip passed")
    }
}
