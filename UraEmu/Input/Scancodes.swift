import UIKit

/// Chuyển ký tự / phím cứng iOS sang PS/2 scancode set 1 (make code).
enum Scancodes {
    static let shift: UInt8 = 0x2A
    static let ctrl: UInt8 = 0x1D
    static let alt: UInt8 = 0x38
    static let esc: UInt8 = 0x01
    static let backspace: UInt8 = 0x0E
    static let tab: UInt8 = 0x0F
    static let enter: UInt8 = 0x1C
    static let space: UInt8 = 0x39
    static let up: UInt8 = 0x48
    static let down: UInt8 = 0x50
    static let left: UInt8 = 0x4B
    static let right: UInt8 = 0x4D

    static func function(_ n: Int) -> UInt8 {
        // F1–F10: 0x3B…0x44, F11: 0x57, F12: 0x58
        switch n {
        case 1...10: return UInt8(0x3A + n)
        case 11: return 0x57
        default: return 0x58
        }
    }

    private static let letters: [Character: UInt8] = [
        "q": 0x10, "w": 0x11, "e": 0x12, "r": 0x13, "t": 0x14, "y": 0x15, "u": 0x16, "i": 0x17, "o": 0x18, "p": 0x19,
        "a": 0x1E, "s": 0x1F, "d": 0x20, "f": 0x21, "g": 0x22, "h": 0x23, "j": 0x24, "k": 0x25, "l": 0x26,
        "z": 0x2C, "x": 0x2D, "c": 0x2E, "v": 0x2F, "b": 0x30, "n": 0x31, "m": 0x32
    ]

    private static let digits: [Character: UInt8] = [
        "1": 0x02, "2": 0x03, "3": 0x04, "4": 0x05, "5": 0x06,
        "6": 0x07, "7": 0x08, "8": 0x09, "9": 0x0A, "0": 0x0B
    ]

    /// Ký tự không cần Shift.
    private static let plain: [Character: UInt8] = [
        "-": 0x0C, "=": 0x0D, "[": 0x1A, "]": 0x1B, ";": 0x27, "'": 0x28,
        "`": 0x29, "\\": 0x2B, ",": 0x33, ".": 0x34, "/": 0x35, " ": 0x39
    ]

    /// Ký tự cần Shift → phím gốc.
    private static let shifted: [Character: Character] = [
        "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
        "_": "-", "+": "=", "{": "[", "}": "]", ":": ";", "\"": "'", "~": "`", "|": "\\", "<": ",", ">": ".", "?": "/"
    ]

    /// Trả về (scancode, cần shift) cho một ký tự gõ từ bàn phím mềm.
    static func code(for ch: Character) -> (UInt8, Bool)? {
        if ch == "\n" || ch == "\r" { return (enter, false) }
        if ch == "\t" { return (tab, false) }
        if let c = letters[ch] { return (c, false) }
        if let c = digits[ch] { return (c, false) }
        if let c = plain[ch] { return (c, false) }
        if ch.isUppercase, let lower = ch.lowercased().first, let c = letters[lower] { return (c, true) }
        if let base = shifted[ch] {
            if let c = digits[base] ?? plain[base] { return (c, true) }
        }
        return nil
    }

    /// HID usage (bàn phím cứng) → scancode.
    static func code(forHID usage: UIKeyboardHIDUsage) -> UInt8? {
        let raw = usage.rawValue
        if (0x04...0x1D).contains(raw) {
            let alphabet = Array("abcdefghijklmnopqrstuvwxyz")
            return letters[alphabet[Int(raw - 0x04)]]
        }
        if (0x1E...0x26).contains(raw) { return UInt8(0x02 + (raw - 0x1E)) } // 1…9
        switch usage {
        case .keyboard0: return 0x0B
        case .keyboardReturnOrEnter: return enter
        case .keyboardEscape: return esc
        case .keyboardDeleteOrBackspace: return backspace
        case .keyboardTab: return tab
        case .keyboardSpacebar: return space
        case .keyboardHyphen: return 0x0C
        case .keyboardEqualSign: return 0x0D
        case .keyboardOpenBracket: return 0x1A
        case .keyboardCloseBracket: return 0x1B
        case .keyboardSemicolon: return 0x27
        case .keyboardQuote: return 0x28
        case .keyboardGraveAccentAndTilde: return 0x29
        case .keyboardBackslash: return 0x2B
        case .keyboardComma: return 0x33
        case .keyboardPeriod: return 0x34
        case .keyboardSlash: return 0x35
        case .keyboardLeftShift, .keyboardRightShift: return shift
        case .keyboardLeftControl, .keyboardRightControl: return ctrl
        case .keyboardLeftAlt, .keyboardRightAlt: return alt
        case .keyboardUpArrow: return up
        case .keyboardDownArrow: return down
        case .keyboardLeftArrow: return left
        case .keyboardRightArrow: return right
        case .keyboardF1: return function(1)
        case .keyboardF2: return function(2)
        case .keyboardF3: return function(3)
        case .keyboardF4: return function(4)
        case .keyboardF5: return function(5)
        case .keyboardF6: return function(6)
        case .keyboardF7: return function(7)
        case .keyboardF8: return function(8)
        case .keyboardF9: return function(9)
        case .keyboardF10: return function(10)
        case .keyboardF11: return function(11)
        case .keyboardF12: return function(12)
        default: return nil
        }
    }
}
