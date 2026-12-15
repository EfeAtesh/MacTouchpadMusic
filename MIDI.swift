import Foundation

// Format 0, 480 ticks per quarter at 120 bpm.
struct Take {
    let start: Double
    private var lastTick = 0
    private var held: UInt8?
    private var track: [UInt8] = [0, 0xff, 0x51, 3, 7, 0xa1, 0x20]
    private(set) var count = 0

    init(start: Double) { self.start = start }

    private mutating func delta(_ tick: Int) {
        var n = min(0x0fffffff, max(0, tick - lastTick))
        lastTick = tick
        var bytes = [UInt8(n & 127)]
        while n >= 128 {
            n >>= 7
            bytes.append(UInt8(n & 127) | 128)
        }
        track += bytes.reversed()
    }

    private var wheel = 8192

    // Pitch bend range on the receiving instrument is ±2 semitones.
    mutating func bend(_ semitones: Double, at time: Double) {
        let value = min(16383,max(0,8192 + Int((semitones * 4096).rounded())))
        guard held != nil, value != wheel else { return }
        delta(max(lastTick, Int(((time - start) * 960).rounded())))
        track += [0xe0, UInt8(value & 127), UInt8(value >> 7)]
        wheel = value
    }

    mutating func change(_ pitch: UInt8?, velocity: UInt8, at time: Double) {
        guard pitch != held else { return }
        let tick = max(lastTick, Int(((time - start) * 960).rounded()))
        if let held {
            delta(max(lastTick + 1, tick))
            track += [0x80, held, 0]
            bend(0, at: time)
        }
        if let pitch {
            delta(max(lastTick, tick))
            track += [0x90, pitch, max(1,min(127,velocity))]
            count += 1
        }
        held = pitch
    }

    func file(at time: Double) -> Data {
        var copy = self
        copy.change(nil, velocity: 0, at: time)
        copy.delta(Int(((time - start) * 960).rounded()))
        copy.track += [0xff, 0x2f, 0]
        var data = Data("MThd".utf8)
        data.append(contentsOf: [0,0,0,6, 0,0, 0,1, 1,224])
        data.append(contentsOf: "MTrk".utf8)
        withUnsafeBytes(of: UInt32(copy.track.count).bigEndian) { data.append(contentsOf: $0) }
        data.append(contentsOf: copy.track)
        return data
    }
}
