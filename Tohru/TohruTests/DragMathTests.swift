//
//  DragMathTests.swift
//  TohruTests
//
//  Ported from `DragMathTest.kt`.
//

import Testing
import CoreGraphics
@testable import Tohru

struct DragMathTests {
    @Test func staysUntilHalfTheNeighbour() {
        #expect(DragMath.direction(offset: 40, neighborSize: 120) == 0)
        #expect(DragMath.direction(offset: 61, neighborSize: 120) == 1)
        #expect(DragMath.direction(offset: -61, neighborSize: 120) == -1)
    }

    @Test func residualKeepsTheFingerPosition() {
        #expect(abs(DragMath.residual(offset: 130, neighborSize: 120, direction: 1) - 10) < 0.001)
        #expect(abs(DragMath.residual(offset: -130, neighborSize: 120, direction: -1) + 10) < 0.001)
    }

    @Test func longDragCrossesRowsWithoutLosingPosition() {
        let afterOneSwap = DragMath.residual(offset: 175, neighborSize: 120, direction: 1)
        #expect(abs(afterOneSwap - 55) < 0.001)
        #expect(DragMath.direction(offset: afterOneSwap, neighborSize: 120) == 0)
        #expect(abs(DragMath.residual(offset: 300, neighborSize: 120, direction: 1) - 180) < 0.001)
    }

    @Test func rowTranslationFollowsTheFingerAcrossLayoutMoves() {
        #expect(abs(DragMath.rowTranslation(startTop: 200, fingerDelta: 120, currentTop: 200) - 120) < 0.001)
        #expect(abs(DragMath.rowTranslation(startTop: 200, fingerDelta: 120, currentTop: -100) - 420) < 0.001)
    }

    @Test func dropIndexCountsVisibleCentersAbove() {
        #expect(DragMath.dropIndex(centers: [nil, 150, 250], draggedIndex: 0, draggedCenter: 230) == 1)
        #expect(DragMath.dropIndex(centers: [nil, 150, 250], draggedIndex: 0, draggedCenter: 400) == 2)
        #expect(DragMath.dropIndex(centers: [50, 150, nil], draggedIndex: 2, draggedCenter: 100) == 1)
        #expect(DragMath.dropIndex(centers: [nil, 150, 250], draggedIndex: 0, draggedCenter: 40) == 0)
    }

    @Test func offscreenRowsAreJudgedByTheMeasuredEdge() {
        #expect(DragMath.dropIndex(centers: [nil, nil, 250], draggedIndex: 0, draggedCenter: 100) == 1)
        #expect(DragMath.dropIndex(centers: [50, nil, nil], draggedIndex: 2, draggedCenter: 120) == 1)
        #expect(DragMath.dropIndex(centers: [nil, nil, nil], draggedIndex: 2, draggedCenter: 120) == 2)
    }

    @Test func singleRowLevelNeverMoves() {
        #expect(DragMath.dropIndex(centers: [nil], draggedIndex: 0, draggedCenter: 800) == 0)
        #expect(DragMath.dropIndex(centers: [nil], draggedIndex: 0, draggedCenter: -800) == 0)
    }

    @Test func clampBlockKeepsTheDoneBoundary() {
        #expect(DragMath.clampBlock(dropIndex: 3, blockStart: 0, blockEnd: 3, doneStart: 3, draggedDone: false) == 2)
        #expect(DragMath.clampBlock(dropIndex: 9, blockStart: 0, blockEnd: 3, doneStart: 3, draggedDone: false) == 2)
        #expect(DragMath.clampBlock(dropIndex: -2, blockStart: 0, blockEnd: 3, doneStart: 3, draggedDone: false) == 0)
        #expect(DragMath.clampBlock(dropIndex: 1, blockStart: 0, blockEnd: 3, doneStart: 3, draggedDone: true) == 3)
        #expect(DragMath.clampBlock(dropIndex: 3, blockStart: 0, blockEnd: 3, doneStart: 4, draggedDone: false) == 3)
    }

    @Test func clampBlockStaysInsideItsOwnBlock() {
        #expect(DragMath.clampBlock(dropIndex: 0, blockStart: 4, blockEnd: 6, doneStart: 7, draggedDone: false) == 4)
        #expect(DragMath.clampBlock(dropIndex: 9, blockStart: 4, blockEnd: 6, doneStart: 7, draggedDone: false) == 6)
        #expect(DragMath.clampBlock(dropIndex: 5, blockStart: 0, blockEnd: 2, doneStart: 3, draggedDone: false) == 2)
    }
}
