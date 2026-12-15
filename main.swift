import SwiftUI


func clockTime() -> Double { ProcessInfo.processInfo.systemUptime }

final class Studio: ObservableObject {
    let pad = connectPad()
    @Published var editing = false
    @Published var tuning = Tuning.load() {
        didSet { UserDefaults.standard.set(tuning, forKey:Tuning.storage) }
    }
    @Published var armed = false
    @Published var xy = true
    @Published var point: Position?
    @Published var frequency = 0.0
    var base = 0.0
    var onset = 0.0
    @Published var index: Int?
    @Published var strength = 0
    @Published var recording = false
    @Published var elapsed = 0
    @Published var notes = 0
    @Published var status: Status = .ready
    @Published var language = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "en") ?? .en {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    @Published var saved: URL?
    var keyboard: Int?
    var take: Take?
    var lastPulse = 0.0
    var timer: Timer?
    init() {
        armed = pad
        if !pad { xy = false }
        timer = Timer(timeInterval: 0.008, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func note(_ i: Int) -> UInt8 { xy ? Keyboard.pitches[i] : Tuning.pitch(tuning[i]) }
    @Published var notation = Notation(rawValue: UserDefaults.standard.string(forKey:"notation") ?? "") ?? .letters {
        didSet { UserDefaults.standard.set(notation.rawValue, forKey:"notation") }
    }
    @Published var middleC = UserDefaults.standard.object(forKey:"middleC") as? Int ?? 4 {
        didSet { UserDefaults.standard.set(middleC, forKey:"middleC") }
    }
    func label(_ pitch: UInt8) -> String { notation.label(pitch, middleC:middleC) }
    func name(_ i: Int) -> String { label(note(i)) }
    var pitchRange: String {
        let pitches = xy ? Position.pitches : tuning.map(Tuning.pitch)
        return label(pitches.min()!) + " – " + label(pitches.max()!)
    }
    func writeKey(at now: Double) {
        take?.change(index.map(note),velocity:UInt8(strength),at:now)
        if !xy, let index { take?.bend(Tuning.offset(tuning[index]),at:now) }
    }
    func switchMode(_ value: Bool) {
        silence()
        xy = value
        armed = xy && pad
    }
    func silence() {
        keyboard = nil
        armed = false
        update()
    }
    func update() {
        let now = clockTime()
        if let take {
            let seconds = Int(now - take.start)
            if elapsed != seconds { elapsed = seconds }
        }
        let touch = xy && armed ? Position(contact) : nil
        let next = xy ? touch?.index : keyboard
        let level = touch?.level ?? 0.8
        if next != index {
            if index == nil { onset = now; base = 0; lastPulse = 0 }
            if index != nil && next != nil && !xy {
                take?.change(nil,velocity:0,at:now)
            }
            index = next
            strength = next == nil ? 0 : Int(level * 127)
            writeKey(at:now)
            if let take { notes = take.count }
        }
        guard let next else {
            if point != nil { point = nil }
            return
        }
        guard now - lastPulse >= 0.015 else { return }
        lastPulse = now
        if point != touch { point = touch }
        let target = xy ? Tuning.defaults[next] : tuning[next]
        if base == 0 || !xy { base = target }
        base *= pow(target / base, 0.3)
        let bend = touch?.vibrato(age:now-onset) ?? 0
        let hz = base * pow(2,bend/12)
        if frequency != hz { frequency = hz }
        if xy { take?.bend(bend,at:now) }
        play([(hz,1)],ms:16,level:level)
    }

    @discardableResult func record() -> Bool {
        let time = clockTime()
        if let current = take {
            if current.count > 0 {
                do {
                    let fm = FileManager.default
                    let dir = fm.homeDirectoryForCurrentUser.appendingPathComponent("Music/Timbre/Recordings")
                    try fm.createDirectory(at: dir,withIntermediateDirectories:true)
                    let date = DateFormatter()
                    date.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
                    let file = dir.appendingPathComponent("Timbre " + date.string(from:Date()) + ".mid")
                    try current.file(at:time).write(to:file,options:.withoutOverwriting)
                    saved = file
                    status = .saved(file.lastPathComponent)
                } catch {
                    status = .failed
                    return false
                }
            } else { status = .empty }
            take = nil
            recording = false
            silence()
        } else {
            take = Take(start:time)
            writeKey(at:time)
            notes = take?.count ?? 0
            elapsed = 0
            saved = nil
            recording = true
            armed = xy && pad
            status = .recording
        }
        return true
    }
}

let mint = Color(red:0.53,green:0.96,blue:0.79)
struct Panel: View {
    @ObservedObject var s: Studio
    var body: some View {
        VStack(alignment:.leading,spacing:24) {
            HStack {
                Image(systemName:"waveform").foregroundColor(mint)
                Text("Timbre").bold()
                Spacer()
                Picker("",selection:Binding(get:{ s.xy },set:s.switchMode)) {
                    Text("Trackpad XY").tag(true)
                    Text(s.language.text("Keyboard","Klavye")).tag(false)
                }.pickerStyle(.segmented).frame(width:240).disabled(!s.pad)
                Menu {
                    Picker(s.language.text("Note names","Nota adları"),selection:$s.notation) {
                        ForEach(Notation.allCases,id: \.self) { style in
                            Text(style.title(s.language)).tag(style)
                        }
                    }.pickerStyle(.inline)
                    Divider()
                    Picker(s.language.text("Middle C","Orta Do"),selection:$s.middleC) {
                        ForEach(3...5,id: \.self) { octave in
                            Text(s.notation.label(60,middleC:octave)).tag(octave)
                        }
                    }.disabled(s.notation == .midi)
                } label: {
                    Label(s.language.text("Note names","Nota adları"), systemImage:"music.note")
                }.frame(width:140).font(.body)
                Picker("", selection:$s.language) {
                    Text("English").tag(Language.en)
                    Text("Türkçe").tag(Language.tr)
                }.labelsHidden().frame(width:112).font(.body)
            }.font(.title)
            HStack(alignment:.lastTextBaseline) {
                Text(s.index.map(s.name) ?? "—").font(.system(size:52,weight:.medium,design:.rounded))
                Text(s.index == nil ? s.pitchRange : String(format:"%.1f Hz",s.frequency)).monospacedDigit()
                Spacer()
                if s.xy {
                    if let p = s.point {
                        Text(String(format:"X %.2f   Y %.2f",p.x,p.y)).monospacedDigit().foregroundColor(mint)
                    }
                    Button(s.armed ? s.language.text("Pause  ·  Space","Duraklat  ·  Boşluk") : s.language.text("Play  ·  Space","Çalmaya başla  ·  Boşluk")) {
                        s.armed.toggle()
                    }
                } else {
                    Button {
                        s.silence()
                        s.editing = true
                    } label: {
                        Label(s.language.text("Tune keys","Tuşları ayarla"),systemImage:"slider.horizontal.3")
                    }.disabled(s.recording)
                     .sheet(isPresented:$s.editing) { TuningEditor(s:s) }
                }
            }
            if s.xy {
                Surface(s:s)
                Text(s.language.text("X   →   Pitch                     Y   ↑   Vibrato                     Contact area   ·   Velocity","X   →   Nota                     Y   ↑   Vibrato                     Temas alanı   ·   Şiddet")).foregroundColor(.secondary)
            } else {
                KeyGrid(s:s)
                Text(s.language.text("By default, the bottom row plays one octave lower.","Varsayılan ayarda alt sıra bir oktav daha pes çalar.")).foregroundColor(.secondary)
            }
            if !hasMotor {
                Text(s.language.text("Trackpad motor unavailable. MIDI recording only.","Trackpad motoru bulunamadı. Yalnızca MIDI kaydı kullanılabilir.")).foregroundColor(.orange)
            }
            Divider()
            HStack(spacing:18) {
                Button { s.record() } label: {
                    Label(s.recording ? s.language.text("Stop  ⌘R","Durdur  ⌘R") : s.language.text("Record  ⌘R","Kayıt  ⌘R"),systemImage:s.recording ? "stop.fill" : "circle.fill")
                        .frame(width:110,height:30)
                }.buttonStyle(.borderedProminent).tint(.red)
                Text(String(format:"%02d:%02d",s.elapsed/60,s.elapsed%60)).font(.title2.monospacedDigit())
                Text(s.language.count(s.notes)).foregroundColor(.secondary)
                Spacer()
                if let file = s.saved {
                    Button(s.language.text("Show in Finder","Finder’da göster")) { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                }
            }
            Text(s.status.label(s.language)).foregroundColor(s.recording ? .red : mint)
        }.padding(32).frame(width:760).background(Color(red:0.065,green:0.078,blue:0.11))
         .preferredColorScheme(.dark)
    }
}

final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let studio = Studio()
    var window: NSWindow!
    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentViewController:NSHostingController(rootView:Panel(s:studio)))
        window.styleMask = [.titled,.closable,.miniaturizable]
        window.title = "Timbre"
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [studio] e in
            guard !studio.editing else { return e }
            guard let key = e.charactersIgnoringModifiers?.lowercased().first else { return e }
            if e.type == .keyUp {
                if Keyboard.index(key) == studio.keyboard { studio.keyboard = nil; studio.update() }
                return e
            }
            if e.modifierFlags.contains(.command) {
                if key == "r" {
                    if !e.isARepeat { studio.record() }
                    return nil
                }
                if key == "q" || key == "w" { NSApp.terminate(nil); return nil }
                return e
            }
            guard !e.isARepeat else { return nil }
            if key == " " && studio.xy && studio.pad { studio.armed.toggle() }
            else if !studio.xy, let i = Keyboard.index(key) { studio.keyboard = i; studio.update() }
            else { return e }
            return nil
        }
    }
    func windowDidResignKey(_ notification: Notification) { studio.silence() }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.terminate(nil); return false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if studio.recording && !studio.record() { return .terminateCancel }
        studio.timer?.invalidate()

        disconnectPad()
        return .terminateNow
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = Delegate()
app.delegate = delegate
app.run()

struct Surface: View {
    @ObservedObject var s: Studio
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            ZStack {
                LinearGradient(colors:[mint.opacity(0.14),.white.opacity(0.03)],startPoint:.top,endPoint:.bottom)
                HStack(spacing:0) {
                    ForEach(Position.pitches.indices,id: \.self) { i in
                        let active = s.index == i
                        Text(s.name(i)).font(.headline).foregroundColor(active ? mint : .white.opacity(0.65))
                            .padding(.bottom,16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
                            .background(active ? mint.opacity(0.15) : .clear)
                            .overlay(alignment:.leading) { Divider() }
                    }
                }
                ForEach(1..<5) { i in
                    Rectangle().fill(.white.opacity(0.08)).frame(height:1)
                        .position(x:width/2,y:height*CGFloat(i)/5)
                }
                if let p = s.point {
                    let x = width * p.x
                    let y = height * (1-p.y)
                    Rectangle().fill(mint.opacity(0.45)).frame(height:1).position(x:width/2,y:y)
                    Rectangle().fill(mint.opacity(0.45)).frame(width:1).position(x:x,y:height/2)
                    Circle().fill(mint).frame(width:16,height:16).shadow(color:mint,radius:12)
                        .position(x:min(width-10,max(10,x)),y:min(height-10,max(10,y)))
                } else {
                    Text(s.armed ? s.language.text("Touch and slide on the trackpad","Trackpad’e dokun ve kaydır") : s.language.text("Paused","Duraklatıldı")).foregroundColor(mint)
                }
            }.clipShape(RoundedRectangle(cornerRadius:16))
             .overlay(RoundedRectangle(cornerRadius:16).stroke(mint.opacity(0.25)))
        }.frame(height:260)
    }
}


struct KeyGrid: View {
    @ObservedObject var s: Studio
    var body: some View {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:10),spacing:8) {
                ForEach(Keyboard.keys.indices,id: \.self) { i in
                    let active = s.index == i
                    VStack {
                        Text(s.name(i)).bold()
                        Text(String(format:"%.2f",s.tuning[i])).font(.caption.monospacedDigit()).foregroundColor(active ? .black : mint).minimumScaleFactor(0.7).lineLimit(1)
                        Spacer()
                        Text(String(Keyboard.keys[i]).uppercased()).opacity(0.65)
                    }.padding(.vertical,18).frame(maxWidth:.infinity).frame(height:126)
                     .contentShape(Rectangle())
                     .gesture(DragGesture(minimumDistance:0).onChanged { _ in
                         s.keyboard = i
                         s.update()
                     }.onEnded { _ in
                         s.keyboard = nil
                         s.update()
                     })
                     .foregroundColor(active ? .black : .white)
                     .background(RoundedRectangle(cornerRadius:13).fill(active ? mint : Color.white.opacity(i%5 == 0 ? 0.16 : 0.08)))
                }
            }
    }
}

struct TuningEditor: View {
    @ObservedObject var s: Studio
    @State private var fields: [String]
    @Environment(\.dismiss) var dismiss

    init(s: Studio) {
        self.s = s
        _fields = State(initialValue: s.tuning.map(Self.display))
    }

    static func display(_ hz: Double) -> String { String(format:"%.2f",hz) }
    var lang: Language { s.language }
    var values: [Double] {
        fields.indices.compactMap { i in
            if fields[i] == Self.display(Tuning.defaults[i]) { return Tuning.defaults[i] }
            if fields[i] == Self.display(s.tuning[i]) { return s.tuning[i] }
            return Tuning.parse(fields[i])
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Text(lang.text("Keyboard tuning","Klavye akordu")).font(.title2.bold())
            Text(lang.text("App range: 391.99–2093.01 Hz (\(s.label(67))–\(s.label(96))). Apple does not specify a trackpad Hz range in AppKit.",
                           "Uygulama aralığı 391,99–2093,01 Hz (\(s.label(67))–\(s.label(96))). Apple, AppKit’te trackpad için Hz aralığı belirtmiyor."))
                .foregroundColor(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:36) {
                ForEach(0..<2) { row in
                    VStack(spacing:9) {
                        ForEach(0..<10) { offset in
                            let i = row*10+offset
                            HStack {
                                Text(String(Keyboard.keys[i]).uppercased()).bold().frame(width:24)
                                Text(Tuning.parse(fields[i]).map { s.label(Tuning.pitch($0)) } ?? "—")
                                    .foregroundColor(mint).frame(width:48)
                                TextField("Hz",text:$fields[i]).textFieldStyle(.roundedBorder)
                                    .multilineTextAlignment(.trailing).monospacedDigit()
                                    .foregroundColor(Tuning.parse(fields[i]) == nil ? .red : .primary)
                                Text("Hz").foregroundColor(.secondary)
                                Button { fields[i] = Self.display(Tuning.defaults[i]) } label: {
                                    Image(systemName:"arrow.counterclockwise")
                                }.buttonStyle(.plain).help(lang.text("Reset key","Tuşu sıfırla"))
                            }
                        }
                    }
                }
            }
            Divider()
            HStack {
                Button(lang.text("Reset all","Tümünü sıfırla")) { fields = Tuning.defaults.map(Self.display) }
                Spacer()
                Button(lang.text("Cancel","Vazgeç")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(lang.text("Save","Kaydet")) {
                    let result = values
                    guard result.count == fields.count else { return }
                    s.tuning = result
                    dismiss()
                }.keyboardShortcut(.defaultAction).disabled(values.count != fields.count)
            }
        }.padding(24).frame(width:610).preferredColorScheme(.dark)
    }
}
