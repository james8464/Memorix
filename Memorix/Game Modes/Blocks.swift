//
//  Blocks.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation

// MARK: - Model Types

/// A single cell on the 10x10 board
struct BoardCell: Identifiable, Hashable {
    let id = UUID()
    var row: Int
    var col: Int
    var filled: Bool = false
}

/// A shape is defined by a set of relative coordinates (row, col) where (0,0) is the shape's origin.
struct BlockShape: Identifiable, Hashable {
    let id = UUID()
    let blocks: [CGPoint] // using (row, col) as (y, x)
    let color: Color

    /// Normalized size (width, height) in cells
    var size: (width: Int, height: Int) {
        let rows = blocks.map { Int($0.y) }
        let cols = blocks.map { Int($0.x) }
        return ((cols.max() ?? 0) + 1, (rows.max() ?? 0) + 1)
    }

    /// Rotate 90 degrees clockwise
    func rotated() -> BlockShape {
        let rotatedBlocks = blocks.map { pt -> CGPoint in
            let r = Int(pt.y)
            let c = Int(pt.x)
            // rotation: (r, c) -> (c, -r) then normalize to start at (0,0)
            return CGPoint(x: r, y: -c)
        }
        // Normalize top-left to (0,0)
        let minX = Int(rotatedBlocks.map { Int($0.x) }.min() ?? 0)
        let minY = Int(rotatedBlocks.map { Int($0.y) }.min() ?? 0)
        let normalized = rotatedBlocks.map { CGPoint(x: Int($0.x) - minX, y: Int($0.y) - minY) }
        return BlockShape(blocks: normalized, color: color)
    }
}

/// The game state and logic
@Observable
final class BlocksGameModel {
    static let boardSize = 10

    // Board represented as a 2D array of Bool
    var board: [[Bool]]

    // Current available shapes (3 at a time)
    var currentShapes: [BlockShape] = []

    // Score
    var score: Int = 0

    // Game over flag
    var isGameOver: Bool = false

    init() {
        self.board = Array(repeating: Array(repeating: false, count: BlocksGameModel.boardSize), count: BlocksGameModel.boardSize)
        dealNewShapes()
    }

    func reset() {
        board = Array(repeating: Array(repeating: false, count: BlocksGameModel.boardSize), count: BlocksGameModel.boardSize)
        score = 0
        isGameOver = false
        dealNewShapes()
    }

    // MARK: - Shapes

    private func allShapeDefinitions() -> [[CGPoint]] {
        // Each shape is a set of points relative to (0,0)
        // Basic shapes: single, 2-line, 3-line, 4-line, 5-line, L, square 2x2, T, Z, etc.
        return [
            // single
            [CGPoint(x: 0, y: 0)],
            // 2-line
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0)],
            [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1)],
            // 3-line
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 2, y: 0)],
            [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 0, y: 2)],
            // 4-line
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 3, y: 0)],
            [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 0, y: 2), CGPoint(x: 0, y: 3)],
            // 5-line
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 3, y: 0), CGPoint(x: 4, y: 0)],
            [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 0, y: 2), CGPoint(x: 0, y: 3), CGPoint(x: 0, y: 4)],
            // 2x2 square
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1)],
            // L shapes
            [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 0, y: 2), CGPoint(x: 1, y: 2)],
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 2, y: 1)],
            // T shape (3 wide with center down)
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 1, y: 1)],
            // Z/S shapes
            [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 2, y: 1)],
            [CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 2)]
        ]
    }

    private func randomColor() -> Color {
        let palette: [Color] = [.blue, .green, .orange, .pink, .purple, .red, .teal, .yellow]
        return palette.randomElement() ?? .blue
    }

    private func generateRandomShape() -> BlockShape {
        let defs = allShapeDefinitions()
        let base = defs.randomElement() ?? [CGPoint(x: 0, y: 0)]
        return BlockShape(blocks: base, color: randomColor())
    }

    func dealNewShapes() {
        currentShapes = [generateRandomShape(), generateRandomShape(), generateRandomShape()]
        evaluateGameOverState()
    }

    // MARK: - Placement Logic

    func canPlace(shape: BlockShape, atRow row: Int, col: Int) -> Bool {
        for pt in shape.blocks {
            let r = row + Int(pt.y)
            let c = col + Int(pt.x)
            if r < 0 || r >= BlocksGameModel.boardSize || c < 0 || c >= BlocksGameModel.boardSize { return false }
            if board[r][c] { return false }
        }
        return true
    }

    func place(shape: BlockShape, atRow row: Int, col: Int) {
        guard canPlace(shape: shape, atRow: row, col: col) else { return }
        // Place blocks
        for pt in shape.blocks {
            let r = row + Int(pt.y)
            let c = col + Int(pt.x)
            board[r][c] = true
        }
        // Score: +1 per block placed
        score += shape.blocks.count
        // Clear completed lines
        clearCompletedLines()
        // Remove shape from currentShapes if present
        if let idx = currentShapes.firstIndex(of: shape) {
            currentShapes.remove(at: idx)
        }
        // If all shapes placed, deal new
        if currentShapes.isEmpty {
            dealNewShapes()
        } else {
            evaluateGameOverState()
        }
    }

    private func clearCompletedLines() {
        let size = BlocksGameModel.boardSize
        var rowsToClear: [Int] = []
        var colsToClear: [Int] = []

        // Check rows
        for r in 0..<size {
            if board[r].allSatisfy({ $0 }) { rowsToClear.append(r) }
        }
        // Check cols
        for c in 0..<size {
            var full = true
            for r in 0..<size {
                if !board[r][c] { full = false; break }
            }
            if full { colsToClear.append(c) }
        }
        // Clear and score: +10 per cleared row/column (adjust as desired)
        let clearedCount = rowsToClear.count + colsToClear.count
        if clearedCount > 0 { score += clearedCount * 10 }

        for r in rowsToClear { for c in 0..<size { board[r][c] = false } }
        for c in colsToClear { for r in 0..<size { board[r][c] = false } }
    }

    private func evaluateGameOverState() {
        // If any current shape can be placed somewhere, not game over
        isGameOver = !canPlaceAnyCurrentShape()
    }

    private func canPlaceAnyCurrentShape() -> Bool {
        for shape in currentShapes {
            for r in 0..<BlocksGameModel.boardSize {
                for c in 0..<BlocksGameModel.boardSize {
                    if canPlace(shape: shape, atRow: r, col: c) { return true }
                }
            }
        }
        return false
    }
}

// MARK: - Views

struct BlocksView: View {
    @State private var model = BlocksGameModel()
    @State private var draggingShape: BlockShape? = nil
    @State private var dragOffset: CGSize = .zero
    @State private var tentativeDropRC: (row: Int, col: Int)? = nil

    private let gridPadding: CGFloat = 12

    var body: some View {
        VStack(spacing: 12) {
            header
            boardView
            shapesTray
        }
        .padding()
        .alert("Game Over", isPresented: Binding(
            get: { model.isGameOver },
            set: { _ in }
        )) {
            Button("Restart") { model.reset() }
        } message: {
            Text("No more moves available. Your score: \(model.score)")
        }
    }

    private var header: some View {
        HStack {
            Text("Score: \(model.score)")
                .font(.title)
                .bold()
            Spacer()
            Button("Restart") { model.reset() }
        }
    }

    // 10x10 board
    private var boardView: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let cell = (size - gridPadding * 2) / CGFloat(BlocksGameModel.boardSize)
            ZStack(alignment: .topLeading) {
                // Grid background
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.secondary.opacity(0.15))
                // Grid lines
                gridLines(cell: cell)
                // Filled cells
                ForEach(0..<BlocksGameModel.boardSize, id: \.self) { r in
                    ForEach(0..<BlocksGameModel.boardSize, id: \.self) { c in
                        if model.board[r][c] {
                            Rectangle()
                                .fill(Color.accentColor)
                                .frame(width: cell - 4, height: cell - 4)
                                .position(x: gridPadding + CGFloat(c) * cell + cell/2,
                                          y: gridPadding + CGFloat(r) * cell + cell/2)
                                .animation(.default, value: model.board[r][c])
                        }
                    }
                }

                // Drag preview overlay when hovering a valid drop
                if let shape = draggingShape, let rc = tentativeDropRC {
                    let can = model.canPlace(shape: shape, atRow: rc.row, col: rc.col)
                    shapePreview(shape: shape, cell: cell, originRow: rc.row, originCol: rc.col)
                        .opacity(can ? 0.5 : 0.2)
                        .allowsHitTesting(false)
                }
            }
            .padding(gridPadding)
            .onChange(of: dragOffset) { _, _ in
                updateTentativeDrop(usingCell: cell, in: geo.size)
            }
            .onChange(of: draggingShape) { _, _ in
                updateTentativeDrop(usingCell: cell, in: geo.size)
            }
        }
        .frame(height: 360)
    }

    private func gridLines(cell: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0...BlocksGameModel.boardSize, id: \.self) { i in
                Path { p in
                    let x = gridPadding + CGFloat(i) * cell
                    p.move(to: CGPoint(x: x, y: gridPadding))
                    p.addLine(to: CGPoint(x: x, y: gridPadding + cell * CGFloat(BlocksGameModel.boardSize)))
                }
                .stroke(Color.gray.opacity(0.25), lineWidth: i % 5 == 0 ? 2 : 1)

                Path { p in
                    let y = gridPadding + CGFloat(i) * cell
                    p.move(to: CGPoint(x: gridPadding, y: y))
                    p.addLine(to: CGPoint(x: gridPadding + cell * CGFloat(BlocksGameModel.boardSize), y: y))
                }
                .stroke(Color.gray.opacity(0.25), lineWidth: i % 5 == 0 ? 2 : 1)
            }
        }
    }

    private func shapePreview(shape: BlockShape, cell: CGFloat, originRow: Int, originCol: Int) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(shape.blocks.enumerated()), id: \.offset) { _, pt in
                Rectangle()
                    .fill(shape.color)
                    .frame(width: cell - 4, height: cell - 4)
                    .position(x: gridPadding + CGFloat(originCol + Int(pt.x)) * cell + cell/2,
                              y: gridPadding + CGFloat(originRow + Int(pt.y)) * cell + cell/2)
            }
        }
    }

    private var shapesTray: some View {
        HStack(spacing: 16) {
            ForEach(model.currentShapes) { shape in
                DraggableShapeView(shape: shape, draggingShape: $draggingShape, dragOffset: $dragOffset) { dropRow, dropCol in
                    model.place(shape: shape, atRow: dropRow, col: dropCol)
                }
                .opacity(draggingShape?.id == shape.id ? 0.7 : 1.0)
            }
        }
    }

    private func updateTentativeDrop(usingCell cell: CGFloat, in size: CGSize) {
        guard let shape = draggingShape else {
            tentativeDropRC = nil
            return
        }
        // Map the dragOffset center to board row/col. Assume board is centered within boardView's GeometryReader bounds with padding.
        // The origin of board content inside GeometryReader is at (gridPadding, gridPadding).
        let x = dragOffset.width
        let y = dragOffset.height
        // Convert from offset to cell indices by rounding to nearest cell.
        let col = Int(round((x - gridPadding) / cell))
        let row = Int(round((y - gridPadding) / cell))
        tentativeDropRC = (row: row, col: col)
        // Clamp not strictly needed here; validation happens in canPlace.
        _ = shape
        _ = size
    }
}

// MARK: - Draggable Shape View

struct DraggableShapeView: View {
    let shape: BlockShape
    @Binding var draggingShape: BlockShape?
    @Binding var dragOffset: CGSize
    var onDrop: (_ row: Int, _ col: Int) -> Void

    @State private var localOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            let cell: CGFloat = min(geo.size.width, geo.size.height) / 5 // scale shapes reasonably in tray
            ZStack(alignment: .topLeading) {
                ForEach(Array(shape.blocks.enumerated()), id: \.offset) { _, pt in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(shape.color)
                        .frame(width: cell - 6, height: cell - 6)
                        .offset(x: CGFloat(Int(pt.x)) * cell, y: CGFloat(Int(pt.y)) * cell)
                }
            }
            .frame(width: CGFloat(shape.size.width) * cell, height: CGFloat(shape.size.height) * cell)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        draggingShape = shape
                        localOffset = value.translation
                        dragOffset = value.location.asSize()
                    }
                    .onEnded { value in
                        defer {
                            draggingShape = nil
                            localOffset = .zero
                            dragOffset = .zero
                        }
                        let cellSize = cell
                        let col = Int(round((value.location.x) / cellSize))
                        let row = Int(round((value.location.y) / cellSize))
                        onDrop(row, col)
                    }
            )
        }
        .frame(width: CGFloat(shape.size.width) * 36, height: CGFloat(shape.size.height) * 36)
    }
}

// MARK: - Utilities

private extension CGPoint {
    func asSize() -> CGSize { CGSize(width: x, height: y) }
}

// MARK: - Preview

#Preview("Blocks Game") {
    BlocksView()
}
