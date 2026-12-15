import SwiftUI

private let spectrum: [Color] = [
    .init(red:0.30,green:0.99,blue:0.82), .init(red:0.31,green:0.93,blue:1),
    .init(red:0.37,green:0.76,blue:1), .init(red:0.46,green:0.60,blue:1),
    .init(red:0.63,green:0.54,blue:1), .init(red:0.79,green:0.52,blue:1),
    .init(red:0.97,green:0.51,blue:0.88), .init(red:1,green:0.49,blue:0.66),
    .init(red:1,green:0.58,blue:0.47), .init(red:1,green:0.78,blue:0.46)
]

private struct Ribbon: View {
    let focus: Double?
    let depth: Double
    let phase: Double

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let colors = GraphicsContext.Shading.linearGradient(Gradient(colors:spectrum),
                startPoint:.zero,endPoint:CGPoint(x:w,y:0))
            // Draw a fan of curves sharing the same amplitude envelope.
            let points = Int(w / 3)
            let samples = (0...points).map { i -> (Double,Double,Double,Double) in
                let t = Double(i) / Double(points)
                let a = t * 2 * Double.pi
                let sweep = sin(a * 1.8 - 0.95 + phase) * 0.27 + cos(a * 3.1 + phase) * 0.08
                let reverse = cos(a * 2.4 - 0.15 - phase) * 0.21 - sin(a + 0.6) * 0.07
                let gain = focus.map { exp(-pow((t - $0) * 6,2)) } ?? 0
                let offset = gain * (0.5 - depth) * 0.29
                let bend = cos(a * 2.65 - phase) * 0.17 + gain * 0.17
                return (w*t,h*(0.51 + sweep + offset),h*(0.51 + reverse + offset),h*bend)
            }
            for line in 0...32 {
                let u = Double(line) / 32
                let arc = sin(u * .pi)
                var path = Path()
                for (i,sample) in samples.enumerated() {
                    let y = sample.1 * (1-u) + sample.2 * u + sample.3 * arc
                    let p = CGPoint(x:sample.0,y:y)
                    if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
                }
                let rim = line == 0 || line == 32
                if rim {
                    context.drawLayer { glow in
                        glow.addFilter(.blur(radius:6))
                        glow.opacity = 0.5
                        glow.stroke(path,with:colors,lineWidth:5)
                    }
                }
                context.opacity = rim ? 0.97 : 0.22 + 0.43 * pow(abs(2*u-1),3)
                context.stroke(path,with:colors,lineWidth:rim ? 1.5 : 0.65)
            }
        }.allowsHitTesting(false)
    }
}

struct Surface: View {
    @ObservedObject var s:Studio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var active: Int? {
        if let pitch = s.currentPitch { return (0..<10).first { s.note($0) == pitch } }
        return s.index
    }
    var body: some View {
        let lane = active
        let x = s.point?.x ?? lane.map { (Double($0)+0.5)/10 }
        let y = s.point?.y ?? 0.5
        let moving = !reduceMotion && !s.paused && (s.currentPitch != nil || lane != nil)
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors:[Color(red:0.04,green:0.08,blue:0.13),Color(red:0.045,green:0.043,blue:0.092)],startPoint:.top,endPoint:.bottom)
                LinearGradient(colors:spectrum,startPoint:.leading,endPoint:.trailing)
                    .opacity(0.18).mask(LinearGradient(colors:[.clear,.white,.clear],startPoint:.top,endPoint:.bottom))
                HStack(spacing:0) {
                    ForEach(0..<10,id:\.self) { i in
                        let lit = lane == i
                        let color = spectrum[i]
                        VStack(spacing:0) {
                            Capsule().fill(color.opacity(lit ? 1 : 0.6))
                                .frame(width:lit ? 21 : 5,height:3).padding(.top,14)
                            Spacer()
                        }.frame(maxWidth:.infinity)
                        .background(LinearGradient(colors:[color.opacity(lit ? 0.25 : 0),color.opacity(lit ? 0.09 : 0)],startPoint:.top,endPoint:.bottom))
                        .overlay(alignment:.leading) {
                            if i > 0 {
                                Rectangle().fill(.white.opacity(0.09)).frame(width:0.75)
                                    .padding(.vertical,12)
                            }
                        }
                    }
                }
                TimelineView(.animation(minimumInterval:1/30,paused:!moving)) { tick in
                    let phase = moving ? tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:4) * .pi / 2 : 0
                    Ribbon(focus:x,depth:y,phase:phase)
                }.padding(.top,14).padding(.bottom,53)
                if let p = s.point {
                    let color = spectrum[lane ?? 0]
                    ZStack {
                        Circle().fill(color.opacity(0.22)).frame(width:54,height:54)
                        Circle().stroke(.white.opacity(0.7),lineWidth:1).frame(width:30,height:30)
                        Circle().fill(.white).frame(width:12,height:12).shadow(color:color,radius:7)
                    }.position(x:max(11,min(geo.size.width-11,geo.size.width*p.x)),
                               y:max(11,min(geo.size.height-11,geo.size.height*(1-p.y))))
                }
                HStack(spacing:0) {
                    ForEach(0..<10,id:\.self) { i in
                        let lit = lane == i
                        let tint = spectrum[i]
                        Text(s.name(i)).font(.system(size:15,weight:.semibold,design:.rounded))
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(lit ? Color.black : tint)
                            .frame(maxWidth:.infinity).frame(height:35)
                            .background(lit ? tint : tint.opacity(0.105),in:RoundedRectangle(cornerRadius:10))
                            .overlay(RoundedRectangle(cornerRadius:10).stroke(tint.opacity(0.23)))
                            .shadow(color:lit ? tint.opacity(0.5) : .clear,radius:10)
                            .padding(.horizontal,5)
                    }
                }.padding(.bottom,11).frame(maxHeight:.infinity,alignment:.bottom)
            }.clipShape(RoundedRectangle(cornerRadius:20))
             .overlay(RoundedRectangle(cornerRadius:20).stroke(LinearGradient(colors:spectrum,startPoint:.leading,endPoint:.trailing).opacity(0.32),lineWidth:1))
        }.frame(height:234)
    }
}

struct StageHeader: View {
    @ObservedObject var s:Studio
    var body: some View {
        let pitch = s.currentPitch.map(s.label) ?? s.index.map(s.name)
        HStack(spacing:14) {
            VStack(alignment:.leading,spacing:2) {
                Text(pitch == nil ? s.language.text("RANGE","ARALIK") : s.language.text("NOTE","NOTA"))
                    .font(.system(size:10,weight:.semibold)).tracking(1.4).foregroundStyle(.secondary)
                Text(pitch ?? s.pitchRange).font(.system(size:23,weight:.semibold,design:.rounded)).lineLimit(1)
            }
            if pitch != nil {
                Text(String(format:"%.1f Hz",s.frequency)).font(.system(.body,design:.monospaced)).foregroundStyle(mint)
            }
            Spacer()
            if s.player != nil {
                Label(s.paused ? s.language.text("Paused","Duraklatıldı") : s.language.text("MIDI playback","MIDI çalıyor"),systemImage:"waveform").foregroundStyle(mint)
            } else if s.xy {
                if let p = s.point {
                    Text(String(format:"X %.2f   Y %.2f",p.x,p.y)).font(.system(.callout,design:.monospaced)).foregroundStyle(.secondary)
                } else if s.armed {
                    Text(s.language.text("Touch and slide on the trackpad","Trackpad’e dokun ve kaydır")).foregroundStyle(.secondary)
                }
                Button { s.armed.toggle() } label: {
                    HStack(spacing:8) {
                        Image(systemName:s.armed ? "pause.fill" : "play.fill").font(.caption)
                        Text(s.armed ? s.language.text("Pause","Duraklat") : s.language.text("Play","Çal")).fontWeight(.semibold)
                        Text(s.language.text("Space","Boşluk")).font(.caption).padding(.horizontal,6).padding(.vertical,2)
                            .background(.black.opacity(0.12),in:RoundedRectangle(cornerRadius:5))
                    }.foregroundStyle(s.armed ? Color.white : Color.black).padding(.horizontal,14).frame(height:34)
                     .background(s.armed ? Color.white.opacity(0.12) : mint,in:Capsule())
                }.buttonStyle(.plain)
            } else {
                Button { s.silence(); s.editing = true } label: {
                    Label(s.language.text("Tune keys","Tuşları ayarla"),systemImage:"slider.horizontal.3")
                }.disabled(s.recording || s.scaleKeys != nil)
                 .sheet(isPresented:$s.editing) { TuningEditor(s:s) }
            }
        }.frame(height:43)
    }
}

struct TouchGuide: View {
    let language:Language
    var body: some View {
        HStack {
            Label(language.text("Pitch","Nota"),systemImage:"arrow.left.and.right")
            Spacer()
            Label("Vibrato",systemImage:"arrow.up.and.down")
            Spacer()
            Label(language.text("Touch intensity","Temas şiddeti"),systemImage:"hand.point.up.left")
        }.font(.callout).foregroundStyle(.secondary).padding(.horizontal,10)
    }
}
