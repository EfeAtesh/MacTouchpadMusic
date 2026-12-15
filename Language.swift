enum Language: String, CaseIterable {
    case en, tr
    func text(_ english: String, _ turkish: String) -> String {
        self == .tr ? turkish : english
    }
    func count(_ n: Int) -> String {
        text(n == 1 ? "1 note" : "\(n) notes", "\(n) nota")
    }
}

enum Status {
    case ready, recording, failed, empty, saved(String)
    func label(_ language: Language) -> String {
        switch self {
        case .ready: return language.text("Ready to play", "Çalmaya hazır")
        case .recording: return language.text("Recording MIDI", "MIDI kaydediliyor")
        case .failed: return language.text("Save failed. Recording continues. Try again.", "Kaydedilemedi. Kayıt sürüyor. Tekrar dene.")
        case .empty: return language.text("No notes played. No file saved.", "Nota çalınmadı. Dosya oluşturulmadı.")
        case .saved(let name): return name
        }
    }
}
