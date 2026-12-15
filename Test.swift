import AVFoundation

@main struct Test {
    static func main() throws {
        precondition(Set(KeyLayout.codes).count == 20 && KeyLayout.fallback.count == 20)
        precondition(KeyLayout.codes[10] == 6 && KeyLayout.codes[19] == 44)
        precondition(Scale.parse("0 200 350 500 700 900 1050") != nil)
        for bad in ["0 1","0 0 400 700 900","0 200 300 400 1200","1 2 3 4 5"] {
            precondition(Scale.parse(bad) == nil)
        }
        for scale in Scale.library {
            for root in 0..<12 {
                let pitches = scale.keys(root:root)
                precondition(pitches.count == 20 && pitches.allSatisfy(Tuning.range.contains))
            }
        }
        for notation in Notation.allCases {
            for pitch in UInt8(67)...96 {
                precondition(!notation.label(pitch,root:11).isEmpty)
            }
        }
        precondition(Notation.jianpu.label(62,root:2) == "1")
        precondition(Notation.sargam.label(62,root:2) == "Sa4")
        precondition(Notation.japanese.label(60) == "ハ4")
        precondition(Notation.korean.label(60) == "다4")
        print(Scale.library.count,"scales,",Notation.allCases.count,"notation systems")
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
        let song = try Song(data:data)
        let player = Transport(song,at:10)
        precondition(abs(song.duration-2) < 0.001 && song.notes.count == 3)
        precondition(player.sample(0.1) == nil)
        precondition(player.sample(0.3)?.0 == 72)
        precondition(abs((player.sample(0.6)?.1 ?? 0)-538.58) < 0.1)
        precondition(player.sample(1.1) == nil)
        precondition(player.sample(1.6)?.0 == 69)
        precondition(player.sample(2.1) == nil)
        player.toggle(11)
        precondition(player.position(13) == 1)
        player.toggle(14)
        precondition(player.position(14.5) == 1.5)
        let tunedSong = try Song(data:tuned.file(at:1))
        let customPlayer = Transport(tunedSong,at:0)
        precondition(abs((customPlayer.sample(0)?.1 ?? 0)-432) < 0.01)
        var slow = data
        slow.replaceSubrange(26..<29, with:[0x0f,0x42,0x40]) // 60 BPM
        let slowSong = try Song(data:slow)
        precondition(abs(slowSong.duration-4) < 0.001)
        // Two overlapping notes. The higher one ends while the first is still held.
        let chord = Data([77,84,104,100,0,0,0,6,0,0,0,1,0,100,
                          77,84,114,107,0,0,0,20,
                          0,144,69,90, 50,144,72,100, 50,128,72,0, 50,128,69,0,
                          0,255,47,0])
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".mid")
        try chord.write(to:file)
        defer { try? FileManager.default.removeItem(at:file) }
        let overlap = Transport(try Song(data:Data(contentsOf:file)),at:0)
        precondition(overlap.sample(0.1)?.0 == 69)
        precondition(overlap.sample(0.3)?.0 == 72)
        precondition(overlap.sample(0.6)?.0 == 69)
        precondition(overlap.sample(0.8) == nil)
        print("Playback, 60 BPM, disk import and overlaps passed")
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
