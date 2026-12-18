import SwiftUI

/// Mornix color tokens — DESIGN.md §2.
///
/// Property names map one-to-one onto Asset Catalog color sets
/// (`mxBackground` ↔ `MxBackground`). Look styles up here; never hard-code
/// a literal color in feature code.
///
/// `mxAccent` is for fills / icons / tint only. All orange *text* uses
/// `mxAccentInk` (DESIGN.md §2, V5-3).
extension Color {
    /// 页面底 — L0 background.
    static let mxBackground = Color("MxBackground")
    /// 卡片面 — L1 surface.
    static let mxSurface = Color("MxSurface")
    /// 次级面 — L2 surface (neutral cards, icon-button fill, toggle off).
    static let mxSurface2 = Color("MxSurface2")
    /// 主文字.
    static let mxInk = Color("MxInk")
    /// 次文字.
    static let mxInk2 = Color("MxInk2")
    /// 微文字.
    static let mxInk3 = Color("MxInk3")
    /// 分隔线.
    static let mxLine = Color("MxLine")
    /// 强调·填充 (fill / icon / tint only, never text).
    static let mxAccent = Color("MxAccent")
    /// 强调·文字 (all orange text).
    static let mxAccentInk = Color("MxAccentInk")
    /// 强调·软底.
    static let mxAccentSoft = Color("MxAccentSoft")
    /// 强调色上的文字.
    static let mxOnAccent = Color("MxOnAccent")
    /// 夜幕底 (ringing screen only).
    static let mxNight = Color("MxNight")
    /// 夜幕面.
    static let mxNight2 = Color("MxNight2")
    /// 夜幕面 2.
    static let mxNight3 = Color("MxNight3")
    /// 夜幕文字 (same in light and dark).
    static let mxNightInk = Color("MxNightInk")
    /// 日出色 (same in light and dark).
    static let mxDawn = Color("MxDawn")
    /// 语义·启动.
    static let mxGreen = Color("MxGreen")
    /// 语义·启动软底.
    static let mxGreenSoft = Color("MxGreenSoft")
    /// 语义·停止.
    static let mxRed = Color("MxRed")
    /// 语义·停止软底.
    static let mxRedSoft = Color("MxRedSoft")
    /// 广告位底.
    static let mxAd = Color("MxAd")
    /// 广告位文字.
    static let mxAdInk = Color("MxAdInk")
    /// 「广告 / Ad」徽标底.
    static let mxAdBadge = Color("MxAdBadge")
    /// 标签栏底 (bg @ 92%).
    static let mxTabBg = Color("MxTabBg")
}
