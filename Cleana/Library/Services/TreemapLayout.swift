import CoreGraphics

/// Squarified treemap (Bruls, Huizing and van Wijk): tiles keep close to square, biggest first,
/// packed in strips along the shorter side, like a stock market heatmap.
nonisolated enum TreemapLayout {
    /// One rect per size, in input order. Sizes of zero or less get `.zero`.
    static func squarify(_ sizes: [Double], in rect: CGRect) -> [CGRect] {
        var result = Array(repeating: CGRect.zero, count: sizes.count)
        guard rect.width > 0, rect.height > 0 else { return result }
        let items = sizes.enumerated().filter { $0.element > 0 }.sorted { $0.element > $1.element }
        let total = items.reduce(0) { $0 + $1.element }
        guard total > 0 else { return result }

        let scale = Double(rect.width * rect.height) / total
        let areas = items.map { (index: $0.offset, area: $0.element * scale) }
        var remaining = rect
        var row: [(index: Int, area: Double)] = []
        var i = 0
        while i < areas.count {
            let side = Double(min(remaining.width, remaining.height))
            let candidate = row + [areas[i]]
            if row.isEmpty || worst(candidate, side: side) <= worst(row, side: side) {
                row = candidate
                i += 1
            } else {
                remaining = place(row, in: remaining, into: &result)
                row = []
            }
        }
        if !row.isEmpty { _ = place(row, in: remaining, into: &result) }
        return result
    }

    /// The worst aspect ratio of a strip laid along a side of this length.
    private static func worst(_ row: [(index: Int, area: Double)], side: Double) -> Double {
        let sum = row.reduce(0) { $0 + $1.area }
        guard sum > 0, side > 0, let largest = row.map(\.area).max(), let smallest = row.map(\.area).min() else { return .infinity }
        let side2 = side * side
        let sum2 = sum * sum
        return max(side2 * largest / sum2, sum2 / (side2 * smallest))
    }

    /// Lays a strip along the shorter side and returns the space left after it.
    private static func place(_ row: [(index: Int, area: Double)], in rect: CGRect, into result: inout [CGRect]) -> CGRect {
        let sum = row.reduce(0) { $0 + $1.area }
        if rect.width >= rect.height {
            // Column on the left.
            let width = min(CGFloat(sum) / rect.height, rect.width)
            var y = rect.minY
            for (n, item) in row.enumerated() {
                let height = n == row.count - 1 ? rect.maxY - y : CGFloat(item.area) / width
                result[item.index] = CGRect(x: rect.minX, y: y, width: width, height: height)
                y += height
            }
            return CGRect(x: rect.minX + width, y: rect.minY, width: rect.width - width, height: rect.height)
        } else {
            // Row along the top.
            let height = min(CGFloat(sum) / rect.width, rect.height)
            var x = rect.minX
            for (n, item) in row.enumerated() {
                let width = n == row.count - 1 ? rect.maxX - x : CGFloat(item.area) / height
                result[item.index] = CGRect(x: x, y: rect.minY, width: width, height: height)
                x += width
            }
            return CGRect(x: rect.minX, y: rect.minY + height, width: rect.width, height: rect.height - height)
        }
    }
}
