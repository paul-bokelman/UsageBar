//
//  RingPairing.swift
//  UsageBar
//
//  Groups a provider's menu bar metrics into the slots the merged ring layouts draw.
//

import Foundation

/// How a provider's two round limits (a 5-hour window and its weekly window) are drawn in the menu bar
enum RingLayout: String, CaseIterable, Codable {
    /// One icon per limit, each with its number
    case separate = "separate"
    /// One icon: the 5-hour limit on an outer ring, the weekly limit on an inner ring
    case concentric = "concentric"
    /// One icon: the 5-hour limit on an outer ring, the weekly limit as a pie filling the middle
    case ringAndPie = "ring_and_pie"

    var isMerged: Bool { self != .separate }
}

enum RingPairing {
    /// One position in a provider's row of menu bar icons
    enum Slot<T: Equatable>: Equatable {
        case single(T)
        /// `outer` is the short (5-hour) window, `inner` the weekly one
        case pair(outer: T, inner: T)
    }

    /// Folds each `(outer, inner)` pair whose two halves are both present into one slot,
    /// placed where the first of the two appeared. Everything else keeps its own slot and order.
    static func slots<T: Equatable>(_ types: [T], pairs: [(outer: T, inner: T)]) -> [Slot<T>] {
        var slots: [Slot<T>] = []
        var consumed: [T] = []
        for type in types where !consumed.contains(type) {
            if let pair = pairs.first(where: { ($0.outer == type || $0.inner == type) && types.contains($0.outer) && types.contains($0.inner) }) {
                slots.append(.pair(outer: pair.outer, inner: pair.inner))
                consumed += [pair.outer, pair.inner]
            } else {
                slots.append(.single(type))
            }
        }
        return slots
    }

    /// Whether any pair would merge, i.e. whether the merged layouts change anything
    static func canMerge<T: Equatable>(_ types: [T], pairs: [(outer: T, inner: T)]) -> Bool {
        pairs.contains { types.contains($0.outer) && types.contains($0.inner) }
    }
}
