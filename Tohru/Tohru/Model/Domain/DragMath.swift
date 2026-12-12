//
//  DragMath.swift
//  Tohru
//
//  Keeps a dragged row under the finger: it swaps when the accumulated offset
//  passes half of the neighbour's height and keeps the remainder, so the row
//  never jumps back to the touch point. Translated from `task/DragMath.kt`.
//

import Foundation

enum DragMath {
    static func direction(offset: CGFloat, neighborSize: CGFloat) -> Int {
        let threshold = neighborSize / 2
        if offset > threshold { return 1 }
        if offset < -threshold { return -1 }
        return 0
    }

    static func residual(offset: CGFloat, neighborSize: CGFloat, direction: Int) -> CGFloat {
        offset - CGFloat(direction) * neighborSize
    }

    /// Drop position for a dragged sibling, taken from the eye: the number of
    /// siblings whose measured center sits above the dragged row's center.
    ///
    /// A nil center means the row is outside the viewport; it counts as above
    /// only when it precedes the first measured sibling, so a long drag past
    /// the screen edge keeps extending the range instead of collapsing it.
    static func dropIndex(centers: [CGFloat?], draggedIndex: Int, draggedCenter: CGFloat) -> Int {
        guard let firstMeasured = centers.indices.first(where: {
            $0 != draggedIndex && centers[$0] != nil
        }) else {
            return max(draggedIndex, 0)
        }
        var above = 0
        for index in centers.indices where index != draggedIndex {
            let isAbove: Bool
            if let center = centers[index] {
                isAbove = center < draggedCenter
            } else {
                isAbove = index < firstMeasured
            }
            if isAbove { above += 1 }
        }
        return above
    }

    /// Translation that keeps a dragged row under the finger: its starting
    /// slot plus the finger travel, minus where the layout has moved it since.
    /// The formula is absolute, so recomputing after a scroll or a collapsing
    /// neighbour can never double count.
    static func rowTranslation(startTop: CGFloat, fingerDelta: CGFloat, currentTop: CGFloat) -> CGFloat {
        startTop + fingerDelta - currentTop
    }

    /// Done rows keep the bottom block. A drag can reorder inside its own
    /// block (plain tasks or topics) but never crosses into the other one.
    static func clampBlock(
        dropIndex: Int,
        blockStart: Int,
        blockEnd: Int,
        doneStart: Int,
        draggedDone: Bool
    ) -> Int {
        if blockEnd < blockStart { return blockStart }
        let low = draggedDone ? doneStart : blockStart
        let high = draggedDone ? blockEnd : doneStart - 1
        return min(max(dropIndex, low), max(low, high))
    }
}
