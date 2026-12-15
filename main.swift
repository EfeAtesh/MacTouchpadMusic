import SwiftUI
import AVFoundation

final class Synth {
    let engine = AVAudioEngine()
    private var lock = os_unfair_lock()
    private var target = (frequency: 0.0, gain: 0.0)
    func set(_ hz: Double, _ gain: Double) {
        os_unfair_lock_lock(&lock)
        target = (hz,gain)
        os_unfair_lock_unlock(&lock)
    }
    func start() throws {
        let rate = engine.outputNode.inputFormat(forBus: 0).sampleRate
        guard rate > 0, let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)
        else { throw CocoaError(.featureUnsupported) }
        var phase = 0.0, gain = 0.0, step = 0.0, level = 0.0
        let source = AVAudioSourceNode(format: format) { [weak self] _,_,frames,list in
            if let self, os_unfair_lock_trylock(&self.lock) {
                if self.target.frequency > 0 { step = self.target.frequency / rate }
                level = self.target.gain
                os_unfair_lock_unlock(&self.lock)
            }
            let buffer = UnsafeMutableAudioBufferListPointer(list)[0].mData!.assumingMemoryBound(to: Float.self)
            for i in 0..<Int(frames) {
                gain += (level - gain) * (level > gain ? 0.006 : 0.0015)
                phase += step
                if phase >= 1 { phase -= 1 }
                let a = phase * 2 * Double.pi
                buffer[i] = Float(gain * (sin(a) + 0.22*sin(2*a) + 0.09*sin(3*a)))
            }
            return noErr
        }
        engine.attach(source)
        engine.connect(source,to: engine.mainMixerNode,format: format)
        try engine.start()
    }
}

let keys = Array("asdfghjkl")
let scale = [0,2,4,7,9,12,14,16,19]
func clockTime() -> Double { ProcessInfo.processInfo.systemUptime }

final class Studio: ObservableObject {
    let synth = Synth()
    let pad = connectPad()
    @Published var armed = false
    @Published var haptic = false
    @Published var index: Int?
    @Published var strength = 0
    @Published var recording = false
    @Published var elapsed = 0
    @Published var notes = 0
    @Published var status = "Çalmaya hazır"
    @Published var saved: URL?
    var keyboard: Int?
    var take: Take?
    var lastPulse = 0.0
    var timer: Timer?
    var speaker = true

    init() {
        do { try synth.start() } catch {
            speaker = false
            haptic = hasMotor
            status = "Ses çıkışı açılamadı"
        }
        timer = Timer(timeInterval: 0.008, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func note(_ i: Int) -> UInt8 { UInt8((haptic ? 72 : 60) + scale[i]) }
    func name(_ i: Int) -> String {
        let n = Int(note(i))
        return ["C","","D","","E","","","G","","A","",""][n%12] + String(n/12-1)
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
        let c = contact
        var next = keyboard
        var velocity = 96
        if next == nil && armed && c.down && c.x.isFinite && c.y.isFinite {
            let x = min(1,max(0,Double(c.x))) * Double(scale.count)
            next = min(scale.count-1,Int(x))
            if let index, abs(x - Double(index) - 0.5) < 0.56 { next = index }
            velocity = 25 + Int(min(1,max(0,c.y))*102)
        }
        if next != index {
            index = next
            strength = next == nil ? 0 : velocity
            take?.change(next.map(note),velocity: UInt8(velocity),at: now)
            notes = take?.count ?? notes
            lastPulse = 0
            if next == nil || haptic { synth.set(0,0) }
            else { synth.set(frequency, Double(velocity)/480) }
        }
        if haptic && index != nil && now - lastPulse >= 0.015 {
            play([(frequency,1)],ms:16,level:Float(strength)/127)
            lastPulse = now
        }
    }
    var frequency: Double { 440 * pow(2,(Double(note(index ?? 0))-69)/12) }

    @discardableResult func record() -> Bool {
        let time = clockTime()
        if let current = take {
            if current.count > 0 {
                do {
                    let fm = FileManager.default
                    let dir = fm.homeDirectoryForCurrentUser.appendingPathComponent("Music/Tını")
                    try fm.createDirectory(at: dir,withIntermediateDirectories:true)
                    let date = DateFormatter()
                    date.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
                    let file = dir.appendingPathComponent("Tını " + date.string(from:Date()) + ".mid")
                    try current.file(at:time).write(to:file,options:.withoutOverwriting)
                    saved = file
                    status = file.lastPathComponent
                } catch {
                    status = "Kaydedilemedi · Kayıt sürüyor. Tekrar dene."
                    return false
                }
            } else { status = "Nota çalınmadı, dosya oluşturulmadı" }
            take = nil
            recording = false
            silence()
        } else {
            take = Take(start:time)
            take?.change(index.map(note),velocity:UInt8(strength),at:time)
            notes = take?.count ?? 0
            elapsed = 0
            saved = nil
            recording = true
            armed = pad
            status = "MIDI kaydediliyor"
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
                Text("Tını").bold()
                Spacer()
                Picker("",selection:$s.haptic) {
                    Text("Hoparlör").tag(false)
                    Text("Trackpad motoru").tag(true)
                }.pickerStyle(.segmented).frame(width:260)
                 .disabled(!hasMotor || !s.speaker || s.index != nil)
            }.font(.title)
            HStack(alignment:.lastTextBaseline) {
                Text(s.index.map(s.name) ?? "—").font(.system(size:58,weight:.medium,design:.rounded))
                Text(s.index == nil ? "Do pentatonik" : String(format:"%.1f Hz   /   %d",s.frequency,s.strength))
                Spacer()
                Button(s.pad ? (s.armed ? "Trackpad açık  ·  Boşluk" : "Trackpad kapalı  ·  Boşluk") : "Klavye modu") {
                    s.armed.toggle()
                }.disabled(!s.pad).tint(mint)
            }
            HStack(spacing:6) {
                ForEach(keys.indices,id: \.self) { i in
                    let active = s.index == i
                    VStack {
                        Text(s.name(i)).bold()
                        Spacer()
                        Text(String(keys[i]).uppercased()).opacity(0.65)
                    }.padding(.vertical,18).frame(maxWidth:.infinity)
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
            }.frame(height:185)
            Text("Soldan sağa nota yükselir. Yukarıdan dokunursan daha güçlü çalar.").foregroundColor(.secondary)
            Divider()
            HStack(spacing:18) {
                Button { s.record() } label: {
                    Label(s.recording ? "Durdur  R" : "Kayıt  R",systemImage:s.recording ? "stop.fill" : "circle.fill")
                        .frame(width:110,height:30)
                }.buttonStyle(.borderedProminent).tint(.red)
                Text(String(format:"%02d:%02d",s.elapsed/60,s.elapsed%60)).font(.title2.monospacedDigit())
                Text("\(s.notes) nota").foregroundColor(.secondary)
                Spacer()
                if let file = s.saved {
                    Button("Finder’da göster") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                }
            }
            Text(s.status).foregroundColor(s.recording ? .red : mint)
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
        window.title = "Tını"
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [studio] e in
            guard let key = e.charactersIgnoringModifiers?.lowercased().first else { return e }
            if e.type == .keyUp {
                if keys.firstIndex(of:key) == studio.keyboard { studio.keyboard = nil; studio.update() }
                return e
            }
            if e.modifierFlags.contains(.command) {
                if key == "q" || key == "w" { NSApp.terminate(nil); return nil }
                return e
            }
            guard !e.isARepeat else { return nil }
            if key == "r" { studio.record() }
            else if key == " " && studio.pad { studio.armed.toggle() }
            else if let i = keys.firstIndex(of:key) { studio.keyboard = i; studio.update() }
            else { return e }
            return nil
        }
    }
    func windowDidResignKey(_ notification: Notification) { studio.silence() }
    func windowShouldClose(_ sender: NSWindow) -> Bool { NSApp.terminate(nil); return false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if studio.recording && !studio.record() { return .terminateCancel }
        studio.timer?.invalidate()
        studio.synth.engine.stop()
        disconnectPad()
        return .terminateNow
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = Delegate()
app.delegate = delegate
app.run()
