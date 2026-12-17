import Foundation
import SwiftUI
import UIKit
import Encore

/// Wrapper for `AppearanceConfig`: brand colours and fonts. Unset properties keep the served look.
/// The sheet reads `accentColor`, `backgroundColor`, `surfaceColor`, `textColor`, `onAccentColor` and the
/// two sheet fonts; every other property styles trigger views only. Colours: `#RGB`, `#RRGGBB` or `#RRGGBBAA`.
@objc(EncoreAppearance)
public final class EncoreAppearance: NSObject {
    @objc public var accentColor: String?
    @objc public var backgroundColor: String?
    @objc public var backgroundEndColor: String?
    @objc public var surfaceColor: String?
    @objc public var textColor: String?
    @objc public var secondaryTextColor: String?
    @objc public var trackColor: String?
    @objc public var onAccentColor: String?
    @objc public var colorScheme: EncoreColorScheme = .unspecified
    @objc public var fontFamily: String?
    @objc public var countdownFontFamily: String?
    /// A `CGFloat` in points, or nil.
    @objc public var cornerRadius: NSNumber?
    @objc public var shadow: EncoreShadowStyle = .unspecified
    /// A `CGFloat` in points, or nil.
    @objc public var borderWidth: NSNumber?
    @objc public var borderColor: String?
    @objc public var backgroundImage: String?
    /// `[NSValue valueWithUIEdgeInsets:]`, or nil. Left and right map to leading and trailing.
    @objc public var backgroundImageCapInsets: NSValue?
    @objc public var iconImage: String?
    /// The reward sheet's heading and body fonts. Triggers ignore them.
    @objc public var sheetHeadingFontFamily: String?
    @objc public var sheetBodyFontFamily: String?

    @objc public override init() { super.init() }

    internal var swift: AppearanceConfig {
        let insets = backgroundImageCapInsets.map { value -> EdgeInsets in
            let i = value.uiEdgeInsetsValue
            return EdgeInsets(top: i.top, leading: i.left, bottom: i.bottom, trailing: i.right)
        }
        let sheet = (sheetHeadingFontFamily == nil && sheetBodyFontFamily == nil)
            ? nil
            : SheetAppearance(headingFontFamily: sheetHeadingFontFamily, bodyFontFamily: sheetBodyFontFamily)
        return AppearanceConfig(
            accentColor: accentColor, backgroundColor: backgroundColor, surfaceColor: surfaceColor,
            backgroundEndColor: backgroundEndColor, textColor: textColor, secondaryTextColor: secondaryTextColor,
            trackColor: trackColor, onAccentColor: onAccentColor, colorScheme: colorScheme.swift,
            fontFamily: fontFamily, countdownFontFamily: countdownFontFamily,
            cornerRadius: cornerRadius.map { CGFloat($0.doubleValue) }, shadow: shadow.swift,
            borderWidth: borderWidth.map { CGFloat($0.doubleValue) }, borderColor: borderColor,
            backgroundImage: backgroundImage, backgroundImageCapInsets: insets, iconImage: iconImage,
            sheet: sheet
        )
    }
}
