//
//  ImageHelper.swift
//  UsageBar
//
//  Created by f-is-h on 2025-10-15.
//  Copyright © 2025 f-is-h. All rights reserved.
//

import AppKit

/// 图像处理辅助工具
/// 提供应用图标创建、缓存等功能
enum ImageHelper {
    // MARK: - Cache

    /// SwiftUI 按对象身份比较 `Image(nsImage:)`：每次 body 重算都新建 NSImage 会被当成换图，
    /// 处在动画事务里（切换剩余显示、刷新按钮旋转）就会做一次交叉淡入，看起来是图标闪一下。
    /// 同尺寸复用同一个实例即可避免；返回的图像由调用方只读使用，不要修改。
    private static let iconCache = NSCache<NSString, NSImage>()

    private static func cachedIcon(key: String, make: () -> NSImage?) -> NSImage? {
        let cacheKey = key as NSString
        if let cached = iconCache.object(forKey: cacheKey) { return cached }
        guard let image = make() else { return nil }
        iconCache.setObject(image, forKey: cacheKey)
        return image
    }

    // MARK: - Provider Marks

    /// A provider's hand-drawn mark (see BrandArt). Colored marks sit on their rounded square;
    /// template marks are the bare glyph for the monochrome menu bar.
    static func providerMark(_ provider: ProviderType, size: CGFloat, template: Bool = false) -> NSImage {
        cachedIcon(key: "\(provider.rawValue)-\(size)-t\(template)") {
            BrandArt.markImage(BrandArt.Mark(provider), size: size, template: template)
        }!
    }
}

extension BrandArt.Mark {
    init(_ provider: ProviderType) {
        switch provider {
        case .claude: self = .claude
        case .codex: self = .codex
        case .gemini: self = .gemini
        }
    }
}
