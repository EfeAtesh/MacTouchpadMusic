import Carbon
import Foundation

enum KeyLayout {
    // ANSI virtual key codes identify positions even when the input language changes.
    static let codes: [UInt16] = [0,1,2,3,5,4,38,40,37,41, 6,7,8,9,11,45,46,43,47,44]
    static let fallback = Array("ASDFGHJKL;ZXCVBNM,./").map(String.init)
    static func labels() -> [String] {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source,kTISPropertyUnicodeKeyLayoutData) else { return fallback }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return fallback }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to:UCKeyboardLayout.self)
        return codes.enumerated().map { i,code in
            var state: UInt32 = 0
            var length = 0
            var buffer = [UniChar](repeating:0,count:8)
            let result = UCKeyTranslate(layout,code,UInt16(kUCKeyActionDisplay),0,UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysMask),&state,8,&length,&buffer)
            guard result == noErr, length > 0 else { return fallback[i] }
            let key = String(utf16CodeUnits:buffer,count:length)
            return key == "ı" ? "I" : key.uppercased()
        }
    }
}
