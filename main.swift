import SwiftUI
import UniformTypeIdentifiers


func clockTime() -> Double { ProcessInfo.processInfo.systemUptime }

final class Studio: ObservableObject {
    let pad = connectPad()
    var picking = false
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
    @Published var keyLabels = KeyLayout.labels()
    @Published var scaleName = UserDefaults.standard.string(forKey:"scale") ?? ""
    @Published var root = UserDefaults.standard.integer(forKey:"root")
    @Published var custom = UserDefaults.standard.string(forKey:"intervals") ?? "0 200 350 500 700 900 1050"
    @Published var scaleKeys: [Double]?
    @Published var glass = UserDefaults.standard.bool(forKey:"glass") {
        didSet { UserDefaults.standard.set(glass,forKey:"glass") }
    }
    @Published var scaleEditor = false
    @Published var player: Transport?
    @Published var currentPitch: UInt8?
    @Published var progress = 0.0
    @Published var selected: URL?
    @Published var loadFailed = false
    @Published var paused = false
    let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Music/Timbre/Recordings")
    var frequencies: [Double] { scaleKeys ?? (xy ? Tuning.defaults : tuning) }
    var title: String {
        if scaleName == "custom" { return language.text("Custom","Özel") }
        return scaleName.isEmpty ? language.text("Original","Orijinal") : scaleName
    }
    func choose(_ name:String, tonic:Int) {
        silence()
        scaleName = name
        root = tonic
        var scale = Scale.library.first { $0.name == name }
        if name == "custom", let values = Scale.parse(custom) { scale = Scale("",name,values) }
        scaleKeys = scale?.keys(root:root)
        if scale == nil { scaleName = "" }
        let prefs = UserDefaults.standard
        prefs.set(scaleName,forKey:"scale")
        prefs.set(root,forKey:"root")
        prefs.set(custom,forKey:"intervals")
        armed = xy && pad
    }

    func openFile() {
        silence()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.midi]
        panel.directoryURL = FileManager.default.fileExists(atPath:directory.path) ? directory : directory.deletingLastPathComponent().deletingLastPathComponent()
        picking = true
        defer { picking = false }
        if panel.runModal() == .OK, let url = panel.url {
            selected = url
            loadFailed = false
            progress = 0
            if hasMotor { startPlayback() }
        }
    }
    func startPlayback() {
        guard !recording, hasMotor, let url = selected else { return }
        silence()
        do {
            let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
            guard size <= 16_777_216 else { throw CocoaError(.fileReadTooLarge) }
            let song = try Song(data:Data(contentsOf:url))
            loadFailed = false
            paused = false
            progress = 0
            lastPulse = 0
            player = Transport(song,at:clockTime())
        } catch { loadFailed = true }
    }
    func stopPlayback() {
        player = nil
        currentPitch = nil
        paused = false
        progress = 0
    }
    func advance(_ p:Transport,_ now:Double) {
        guard !paused, now-lastPulse >= 0.015 else { return }
        lastPulse = now
        let time = p.position(now)
        if time >= p.song.duration { stopPlayback(); return }
        progress = time/p.song.duration
        if let (pitch,hz,level) = p.sample(time) {
            if currentPitch != pitch { currentPitch = pitch }
            if frequency != hz { frequency = hz }
            play([(hz,1)],ms:16,level:level)
        } else if currentPitch != nil { currentPitch = nil }
    }
    init() {
        choose(scaleName,tonic:root)
        armed = pad
        if !pad { xy = false }
        timer = Timer(timeInterval: 0.008, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func note(_ i: Int) -> UInt8 { Tuning.pitch(frequencies[i]) }
    @Published var notation = Notation(rawValue: UserDefaults.standard.string(forKey:"notation") ?? "") ?? .letters {
        didSet { UserDefaults.standard.set(notation.rawValue, forKey:"notation") }
    }
    @Published var middleC = UserDefaults.standard.object(forKey:"middleC") as? Int ?? 4 {
        didSet { UserDefaults.standard.set(middleC, forKey:"middleC") }
    }
    func label(_ pitch: UInt8) -> String { notation.label(pitch, middleC:middleC,root:root) }
    func name(_ i: Int) -> String { label(note(i)) }
    var pitchRange: String {
        let pitches = frequencies.prefix(xy ? 10 : 20).map(Tuning.pitch)
        return label(pitches.min()!) + " – " + label(pitches.max()!)
    }
    func writeKey(at now: Double) {
        take?.change(index.map(note),velocity:UInt8(strength),at:now)
        if let index { take?.bend(Tuning.offset(frequencies[index]),at:now) }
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
        if let player { advance(player,now); return }
        if let take {
            let seconds = Int(now - take.start)
            if elapsed != seconds { elapsed = seconds }
        }
        let touch = xy && armed ? Position(contact) : nil
        let next = xy ? touch?.index : keyboard
        let level = touch?.level ?? 0.8
        if next != index {
            if index == nil { onset = now; base = 0; lastPulse = 0 }
            if index != nil && next != nil {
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
        let target = frequencies[next]
        if base == 0 || !xy { base = target }
        base *= pow(target / base, 0.3)
        let bend = touch?.vibrato(age:now-onset) ?? 0
        let hz = base * pow(2,bend/12)
        if frequency != hz { frequency = hz }
        if xy { take?.bend(Tuning.offset(target)+bend,at:now) }
        play([(hz,1)],ms:16,level:level)
    }

    @discardableResult func record() -> Bool {
        guard player == nil else { return false }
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
                    selected = file
                    loadFailed = false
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
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Image(systemName:"waveform").foregroundColor(mint)
                Text("Timbre").bold()
                Spacer()
                Picker("",selection:Binding(get:{ s.xy },set:s.switchMode)) {
                    Text("Trackpad XY").tag(true)
                    Text(s.language.text("Keyboard","Klavye")).tag(false)
                }.pickerStyle(.segmented).frame(width:240).disabled(!s.pad || s.player != nil)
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
                    }.disabled(s.notation == .midi || s.notation == .jianpu)
                } label: {
                    Label(s.language.text("Note names","Nota adları"), systemImage:"music.note")
                }.frame(width:140).font(.body)
                Picker("", selection:$s.language) {
                    Text("English").tag(Language.en)
                    Text("Türkçe").tag(Language.tr)
                }.labelsHidden().frame(width:112).font(.body)
            }.font(.title)
            ScaleBar(s:s)
            StageHeader(s:s)
            if s.xy {
                Surface(s:s)
                TouchGuide(language:s.language)
            } else {
                KeyGrid(s:s).disabled(s.player != nil)
                Text(s.language.text("Keys follow your Mac’s input source. Choose Original to tune individual keys.","Tuşlar Mac’in klavye düzenini izler. Tek tek akort için Orijinal’i seç.")).foregroundColor(.secondary)
            }
            if !hasMotor {
                Text(s.language.text("Trackpad motor unavailable. MIDI recording only.","Trackpad motoru bulunamadı. Yalnızca MIDI kaydı kullanılabilir.")).foregroundColor(.orange)
            }
            Divider()
            PlayerBar(s:s)
            HStack(spacing:18) {
                Button { s.record() } label: {
                    Label(s.recording ? s.language.text("Stop  ⌘R","Durdur  ⌘R") : s.language.text("Record  ⌘R","Kayıt  ⌘R"),systemImage:s.recording ? "stop.fill" : "circle.fill")
                        .frame(width:110,height:30)
                }.buttonStyle(.borderedProminent).tint(.red).disabled(s.player != nil)
                Text(String(format:"%02d:%02d",s.elapsed/60,s.elapsed%60)).font(.title2.monospacedDigit())
                Text(s.language.count(s.notes)).foregroundColor(.secondary)
                Spacer()
                if let file = s.saved {
                    Button(s.language.text("Show in Finder","Finder’da göster")) { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                }
            }
            Text(s.status.label(s.language)).foregroundColor(s.recording ? .red : mint)
        }.padding(24).frame(width:760).modifier(GlassPanel(enabled:s.glass))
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
        NotificationCenter.default.addObserver(forName:NSTextInputContext.keyboardSelectionDidChangeNotification,object:nil,queue:.main) { [weak self] _ in
            self?.studio.keyLabels = KeyLayout.labels()
        }
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [studio] e in
            guard !studio.picking && !studio.editing && !studio.scaleEditor else { return e }
            let key = e.charactersIgnoringModifiers?.lowercased().first
            if e.type == .keyUp {
                if KeyLayout.codes.firstIndex(of:e.keyCode) == studio.keyboard { studio.keyboard = nil; studio.update() }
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
            guard studio.player == nil, !e.isARepeat else { return nil }
            if key == " " && studio.xy && studio.pad { studio.armed.toggle() }
            else if !studio.xy, let i = KeyLayout.codes.firstIndex(of:e.keyCode) { studio.keyboard = i; studio.update() }
            else { return e }
            return nil
        }
    }
    func windowDidBecomeKey(_ notification: Notification) { studio.keyLabels = KeyLayout.labels() }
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

struct KeyGrid: View {
    @ObservedObject var s: Studio
    var body: some View {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:10),spacing:8) {
                ForEach(s.keyLabels.indices,id: \.self) { i in
                    let active = s.index == i || (s.currentPitch != nil && s.currentPitch == s.note(i))
                    VStack {
                        Text(s.name(i)).bold()
                        Text(String(format:"%.2f",s.frequencies[i])).font(.caption.monospacedDigit()).foregroundColor(active ? .black : mint).minimumScaleFactor(0.7).lineLimit(1)
                        Spacer()
                        Text(s.keyLabels[i]).opacity(0.65)
                    }.padding(.vertical,18).frame(maxWidth:.infinity).frame(height:105)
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
                                Text(s.keyLabels[i]).bold().frame(width:24)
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

struct PlayerBar: View {
    @ObservedObject var s: Studio
    var body: some View {
        HStack(spacing:12) {
            Button { s.openFile() } label: {
                Label(s.language.text("Open MIDI","MIDI aç"), systemImage:"folder")
            }.disabled(s.recording || s.player != nil)
            VStack(alignment:.leading,spacing:4) {
                if s.loadFailed {
                    Text(s.language.text("Cannot read MIDI. Try another file.","MIDI okunamadı. Başka bir dosya seç.")).foregroundColor(.orange)
                } else {
                    Text(s.selected?.lastPathComponent ?? s.language.text("Select a recording to play on the trackpad","Trackpad’de çalmak için bir kayıt seç"))
                        .lineLimit(1).truncationMode(.middle)
                }
                ProgressView(value:s.progress).tint(mint)
            }.frame(maxWidth:.infinity,alignment:.leading)
            Button {
                if let player = s.player {
                    player.toggle(clockTime())
                    s.paused = player.paused != nil
                } else { s.startPlayback() }
            } label: {
                Image(systemName:s.player == nil || s.paused ? "play.fill" : "pause.fill")
            }.disabled(!hasMotor || s.recording || s.selected == nil || s.loadFailed)
            Button { s.stopPlayback() } label: { Image(systemName:"stop.fill") }
                .disabled(s.player == nil)
        }
    }
}

struct GlassPanel: ViewModifier {
    let enabled: Bool
    @ViewBuilder func body(content:Content) -> some View {
        if enabled {
            if #available(macOS 26, *) {
                content.glassEffect(.regular,in:RoundedRectangle(cornerRadius:22))
                    .background(backdrop)
            } else {
                content.background(.ultraThinMaterial).background(backdrop)
            }
        } else { content.background(Color(red:0.065,green:0.078,blue:0.11)) }
    }
    var backdrop: some View {
        LinearGradient(colors:[.indigo.opacity(0.8),.black,.teal.opacity(0.85)],startPoint:.topLeading,endPoint:.bottomTrailing)
    }
}

struct ScaleBar: View {
    @ObservedObject var s: Studio
    var body: some View {
        HStack {
            Text(s.language.text("Scale","Dizi")).foregroundColor(.secondary)
            Menu {
                Button(s.language.text("Original","Orijinal")) { s.choose("",tonic:0) }
                ForEach(Set(Scale.library.map(\.region)).sorted(),id:\.self) { region in
                    Menu(region) {
                        ForEach(Scale.library.filter { $0.region == region },id:\.name) { scale in
                            Button(scale.name) { s.choose(scale.name,tonic:s.root) }
                        }
                    }
                }
                Divider()
                Button(s.language.text("Custom scale…","Özel dizi…")) {
                    s.silence()
                    s.scaleEditor = true
                }
            } label: { Text(s.title) }.frame(width:180)
             .disabled(s.recording || s.player != nil)
             .sheet(isPresented:$s.scaleEditor) { IntervalEditor(s:s, input:s.custom) }
            Picker(s.language.text("Root","Karar sesi"),selection:Binding(get:{ s.root },set:{ s.choose(s.scaleName,tonic:$0) })) {
                ForEach(0..<12,id:\.self) { n in
                    Text(["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"][n]).tag(n)
                }
            }.frame(width:150).disabled(s.recording || s.player != nil || s.scaleKeys == nil)
            Spacer()
            Toggle(isOn:$s.glass) {
                if #available(macOS 26,*) { Text("Liquid Glass") }
                else { Text(s.language.text("Liquid Glass · Frosted","Liquid Glass · Buzlu")) }
            }.toggleStyle(.switch).controlSize(.small)
        }
    }
}

struct IntervalEditor: View {
    @ObservedObject var s: Studio
    @State var input:String
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Text(s.language.text("Custom scale","Özel dizi")).font(.title2)
            Text(s.language.text("Enter 5–24 ascending whole cents from 0 to 1199, starting with 0. A semitone is 100 cents.",
                "0 ile başlayarak 0–1199 arasında artan 5–24 tam sayı gir. Bir yarım ses 100 senttir.")).fixedSize(horizontal:false,vertical:true)
            TextField("0 200 350 500 700 900 1050",text:$input)
            HStack {
                Spacer()
                Button(s.language.text("Cancel","Vazgeç")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(s.language.text("Apply","Uygula")) {
                    s.custom = input
                    s.choose("custom",tonic:s.root)
                    dismiss()
                }.disabled(Scale.parse(input) == nil).keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:460)
    }
}
