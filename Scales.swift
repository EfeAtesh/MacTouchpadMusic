import Foundation

struct Scale {
    let region: String
    let name: String
    let cents: [Int]
    init(_ group: String, _ title: String, _ steps: [Int]) {
        region = group
        name = title
        cents = steps
    }

    static func parse(_ str: String) -> [Int]? {
        let tokens = str.split { $0 == "," || $0.isWhitespace }
        let values = tokens.compactMap { Int($0) }
        guard values.count == tokens.count, (5...24).contains(values.count),
              values.first == 0, values.last! < 1200,
              zip(values,values.dropFirst()).allSatisfy({ $0 < $1 }) else { return nil }
        return values
    }

    // Use the full playable register, overlapping the rows for sparse scales.
    func keys(root: Int) -> [Double] {
        let pitches = (4...8).flatMap { octave in
            cents.map { octave*1200 + root*100 + $0 }
        }.filter { (6700...9600).contains($0) }
        let lower = Array(pitches.prefix(10))
        let upper = Array(pitches.prefix(20).suffix(10))
        return (upper + lower).map { 440 * pow(2,(Double($0)-6900)/1200) }
    }

    static let library: [Scale] = {
        var result = [Scale]()
        func add(_ group:String, _ name:String, _ steps:[Int]) {
            result.append(Scale(group,name,steps.map { $0 * 100 }))
        }
        func rotate(_ group:String, _ names:[String], _ base:[Int]) {
            for (i,name) in names.enumerated() {
                add(group,name,base.indices.map { (base[($0+i)%base.count]-base[i]+12)%12 })
            }
        }
        let tr = "Türkiye", ar = "Arab · عربي"
        add(tr,"Hicaz",[0,1,4,5,7,9,10])
        add(tr,"Hicazkâr",[0,1,4,5,7,8,11])
        add(tr,"Nihavend",[0,2,3,5,7,8,10])
        result.append(Scale(tr,"Uşşak",[0,170,300,500,700,800,1000]))
        result.append(Scale(tr,"Hüseyni",[0,170,300,500,700,870,1000]))
        result.append(Scale(tr,"Rast",[0,200,380,500,700,900,1080]))
        add(ar,"Hijaz",[0,1,4,5,7,8,10])
        add(ar,"Nahawand",[0,2,3,5,7,8,11])
        add(ar,"Kurd",[0,1,3,5,7,8,10])
        result.append(Scale(ar,"Bayati",[0,150,300,500,700,800,1000]))
        result.append(Scale(ar,"Rast · راست",[0,200,350,500,700,900,1050]))
        result.append(Scale("Iran · ایران","Shur · شور",[0,150,300,500,700,800,1000]))
        rotate("China · 中国",["Gong 宫","Shang 商","Jue 角","Zhi 徵","Yu 羽"],[0,2,4,7,9])
        let jp = "Japan · 日本"
        add(jp,"Hirajoshi",[0,2,3,7,8])
        add(jp,"Insen",[0,1,5,7,10])
        add(jp,"Iwato",[0,1,5,6,10])
        add(jp,"Yo",[0,2,5,7,9])
        let india = "India · भारत"
        add(india,"Bhairav",[0,1,4,5,7,8,11])
        add(india,"Bhairavi",[0,1,3,5,7,8,10])
        add(india,"Bhupali",[0,2,4,7,9])
        add(india,"Yaman",[0,2,4,6,7,9,11])
        add(india,"Kafi",[0,2,3,5,7,9,10])
        add(india,"Malkauns",[0,3,5,8,10])
        add("Ethiopia","Tizita major",[0,2,4,7,9])
        add("Ethiopia","Tizita minor",[0,2,3,7,8])
        add("Europe","Hungarian minor",[0,2,3,6,7,8,11])
        add("Europe","Romanian minor",[0,2,3,6,7,9,10])
        add("Blues & Jazz","Minor blues",[0,3,5,6,7,10])
        add("Blues & Jazz","Major blues",[0,2,3,4,7,9])
        add("Blues & Jazz","Bebop dominant",[0,2,4,5,7,9,10,11])
        rotate("Diatonic",["Ionian","Dorian","Phrygian","Lydian","Mixolydian","Aeolian","Locrian"],[0,2,4,5,7,9,11])
        add("Other","Chromatic",Array(0...11))
        add("Other","Whole tone",[0,2,4,6,8,10])
        add("Other","Harmonic minor",[0,2,3,5,7,8,11])
        add("Other","Melodic minor",[0,2,3,5,7,9,11])
        return result
    }()
}
