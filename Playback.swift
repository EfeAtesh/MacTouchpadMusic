import AVFoundation

struct Song {
    struct Note {
        let start, end: Double
        let pitch: UInt8
        let channel: UInt32
        let velocity: Float
    }
    struct Bend {
        let time: Double
        let channel: UInt32
        let amount: Double
    }
    let notes: [Note]
    let bends: [Bend]
    let duration: Double

    init(data: Data) throws {
        let seq = AVAudioSequencer(audioEngine:AVAudioEngine())
        try seq.load(from:data,options:[])
        var tones = [Note](), changes = [Bend]()
        for track in seq.tracks where track.lengthInBeats > 0 {
            track.enumerateEvents(in:AVMakeBeatRange(0,track.lengthInBeats+1)) { event, beat, _ in
                let start = seq.seconds(forBeats:beat.pointee)
                if let n = event as? AVMIDINoteEvent, n.duration > 0, n.velocity > 0 {
                    let end = seq.seconds(forBeats:beat.pointee+n.duration)
                    tones.append(Note(start:start,end:end,pitch:UInt8(n.key),channel:n.channel,velocity:Float(n.velocity)/127))
                } else if let b = event as? AVMIDIPitchBendEvent {
                    changes.append(Bend(time:start,channel:b.channel,amount:(Double(b.value)-8192)/4096))
                }
            }
        }
        guard let last = tones.map({ $0.end }).max(),last.isFinite,last > 0 else { throw CocoaError(.fileReadCorruptFile) }
        duration = last
        notes = tones.sorted { $0.start < $1.start }
        bends = changes.sorted { $0.time < $1.time }
    }
}

// Advances in song time. The most recently pressed note gets the motor.
final class Transport {
    let song: Song
    var origin: Double
    var paused: Double?
    private var cursor = 0, wheel = 0
    private var active = [Song.Note]()
    private var amounts = [UInt32:Double]()
    init(_ song: Song, at time: Double) { self.song = song; origin = time }
    func position(_ now: Double) -> Double { (paused ?? now) - origin }
    func toggle(_ now: Double) {
        if let paused { origin += now-paused; self.paused = nil }
        else { paused = now }
    }
    func sample(_ time: Double) -> (UInt8,Double,Float)? {
        while cursor < song.notes.count && song.notes[cursor].start <= time {
            active.append(song.notes[cursor])
            cursor += 1
        }
        active.removeAll { $0.end <= time }
        while wheel < song.bends.count && song.bends[wheel].time <= time {
            let b = song.bends[wheel]
            amounts[b.channel] = b.amount
            wheel += 1
        }
        guard let n = active.last else { return nil }
        var pitch = Int(n.pitch)
        while pitch < 67 { pitch += 12 }
        while pitch > 96 { pitch -= 12 }
        let hz = 440 * pow(2,(Double(pitch)-69+(amounts[n.channel] ?? 0))/12)
        return (UInt8(pitch),hz,n.velocity)
    }
}
