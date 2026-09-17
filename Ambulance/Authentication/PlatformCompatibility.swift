import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

#if canImport(UIKit)
typealias AppKeyboardType = UIKeyboardType
typealias AppTextInputAutocapitalization = TextInputAutocapitalization
#else
enum AppKeyboardType {
    case `default`
    case emailAddress
    case phonePad
    case numberPad
    case decimalPad
    case URL
    case asciiCapable
}

enum AppTextInputAutocapitalization {
    case never
    case words
    case sentences
}
#endif

extension Color {
    static var appSystemBackground: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemBackground)
        #elseif canImport(AppKit)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color.white
        #endif
    }

    static var appSecondarySystemBackground: Color {
        #if canImport(UIKit)
        Color(uiColor: .secondarySystemBackground)
        #elseif canImport(AppKit)
        Color(nsColor: .underPageBackgroundColor)
        #else
        Color.gray.opacity(0.08)
        #endif
    }

    static var appSystemGroupedBackground: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemGroupedBackground)
        #elseif canImport(AppKit)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color.gray.opacity(0.08)
        #endif
    }

    static var appSecondarySystemGroupedBackground: Color {
        #if canImport(UIKit)
        Color(uiColor: .secondarySystemGroupedBackground)
        #elseif canImport(AppKit)
        Color(nsColor: .controlBackgroundColor)
        #else
        Color.gray.opacity(0.12)
        #endif
    }

    static var appSystemGray: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemGray)
        #elseif canImport(AppKit)
        Color(nsColor: .systemGray)
        #else
        Color.gray
        #endif
    }

    static var appSystemGray3: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemGray3)
        #else
        Color.gray.opacity(0.45)
        #endif
    }

    static var appSystemGray4: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemGray4)
        #else
        Color.gray.opacity(0.35)
        #endif
    }

    static var appSystemGray5: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemGray5)
        #else
        Color.gray.opacity(0.25)
        #endif
    }

    static var appSystemGray6: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemGray6)
        #else
        Color.gray.opacity(0.15)
        #endif
    }
}

extension View {
    @ViewBuilder
    func appKeyboardType(_ keyboardType: AppKeyboardType) -> some View {
        #if canImport(UIKit)
        self.keyboardType(keyboardType)
        #else
        self
        #endif
    }

    @ViewBuilder
    func appTextInputAutocapitalization(_ autocapitalization: AppTextInputAutocapitalization) -> some View {
        #if canImport(UIKit)
        self.textInputAutocapitalization(autocapitalization)
        #else
        self
        #endif
    }
}
