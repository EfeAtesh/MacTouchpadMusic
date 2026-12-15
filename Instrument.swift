import Foundation

struct Position: Equatable {
    static let pitches: [UInt8] = [79,81,83,84,88,89,91,93,95,96]
    let x: Double
    let y: Double
    let level: Float

    init?(_ c: Contact) {
        guard c.down, c.x.isFinite, c.y.isFinite, c.size.isFinite else { return nil }
        x = min(1,max(0,Double(c.x)))
        y = min(1,max(0,Double(c.y)))
        level = min(1,max(0.5,0.3 + c.size * 0.8))
    }
    var index: Int { min(Self.pitches.count-1, Int(x * Double(Self.pitches.count))) }
    func vibrato(age: Double) -> Double {
        (0.05 + 0.45*y) * sin(2 * .pi * 6 * age)
    }
}

enum Keyboard {
    static let pitches = Position.pitches + Position.pitches.map { $0 - 12 }

}

enum Tuning {
    static let defaults = Keyboard.pitches.map { 440 * pow(2, (Double($0)-69)/12) }
    // Rounded outwards to include the existing G4 and C7 pitches.
    static let range = 391.99...2093.01
    static let storage = "keyboardHz.v1"

    static func load(_ store: UserDefaults = .standard) -> [Double] {
        guard let values = store.array(forKey: storage) as? [Double],
              values.count == defaults.count, values.allSatisfy(range.contains)
        else { return defaults }
        return values
    }

    static func parse(_ text: String) -> Double? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let hz = Double(input), range.contains(hz) else { return nil }
        return hz
    }

    static func midi(_ hz: Double) -> Double { 69 + 12 * log2(hz / 440) }
    static func pitch(_ hz: Double) -> UInt8 { UInt8(midi(hz).rounded()) }
    static func offset(_ hz: Double) -> Double { midi(hz) - midi(hz).rounded() }
}

enum Notation: String, CaseIterable {
    case letters, solfege, german, jianpu, sargam, japanese, korean, cyrillic, arabic, persian, midi

    private var names: [String] {
        switch self {
        case .letters: return ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"]
        case .solfege: return ["Do","Do♯","Re","Re♯","Mi","Fa","Fa♯","Sol","Sol♯","La","La♯","Si"]
        case .german: return ["C","Cis","D","Dis","E","F","Fis","G","Gis","A","B","H"]
        case .jianpu: return ["1","♯1","2","♯2","3","4","♯4","5","♯5","6","♯6","7"]
        case .sargam: return ["Sa","re","Re","ga","Ga","ma","Ma","Pa","dha","Dha","ni","Ni"]
        case .japanese: return ["ハ","嬰ハ","ニ","嬰ニ","ホ","ヘ","嬰ヘ","ト","嬰ト","イ","嬰イ","ロ"]
        case .korean: return ["다","다♯","라","라♯","마","바","바♯","사","사♯","가","가♯","나"]
        case .cyrillic: return ["До","До♯","Ре","Ре♯","Ми","Фа","Фа♯","Соль","Соль♯","Ля","Ля♯","Си"]
        case .arabic: return ["دو","دو♯","ري","ري♯","مي","فا","فا♯","صول","صول♯","لا","لا♯","سي"]
        case .persian: return ["دو","دو♯","ر","ر♯","می","فا","فا♯","سل","سل♯","لا","لا♯","سی"]
        case .midi: return []
        }
    }

    func label(_ pitch: UInt8, middleC: Int = 4, root: Int = 0) -> String {
        if self == .midi { return String(pitch) }
        let n = Int(pitch) - ((self == .jianpu || self == .sargam) ? root : 0)
        if self == .jianpu {
            let octave = n / 12 - 5
            return names[(n+12)%12] + String(repeating: octave >= 0 ? "\u{0307}" : "\u{0323}",count:abs(octave))
        }
        return names[(n+12) % 12] + String(n / 12 - 5 + middleC)
    }

    func title(_ language: Language) -> String {
        switch self {
        case .letters: return language.text("Letters (C D E)", "Harfler (C D E)")
        case .solfege: return "Do Re Mi"
        case .german: return language.text("German (H)", "Alman (H)")
        case .jianpu: return "简谱 · Jianpu"
        case .sargam: return "सरगम · Sargam"
        case .japanese: return "日本語 · ハニホ"
        case .korean: return "한국어 · 다라마"
        case .cyrillic: return "До Ре Ми"
        case .arabic: return "العربية · دو ري مي"
        case .persian: return "فارسی · دو ر می"
        case .midi: return language.text("MIDI numbers", "MIDI numaraları")
        }
    }
}
