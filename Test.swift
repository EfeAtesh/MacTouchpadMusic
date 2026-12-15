import AVFoundation

@main struct Test {
    static func main() throws {
        var take = Take(start: 10)
        take.change(60,velocity:75,at:10.25)
        take.change(60,velocity:90,at:10.3)
        take.change(64,velocity:110,at:10.75)
        take.change(nil,velocity:0,at:11)
        take.change(69,velocity:127,at:11.5)
        let data = take.file(at:12)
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
        print("MIDI round trip passed")
    }
}
