import Foundation
import Testing
@testable import Cleana

struct FolderScannerTests {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "SpaceMapTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root.appending(path: "a/deep"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appending(path: "b"), withIntermediateDirectories: true)
        try Data(count: 200_000).write(to: root.appending(path: "a/deep/big.bin"))
        try Data(count: 50_000).write(to: root.appending(path: "b/small.bin"))
        try FileManager.default.createSymbolicLink(at: root.appending(path: "link"), withDestinationURL: root.appending(path: "a"))
        try FileManager.default.linkItem(at: root.appending(path: "b/small.bin"), to: root.appending(path: "b/hardlink.bin"))
    }

    private func allocated(_ path: String) throws -> Int64 {
        Int64(try root.appending(path: path).resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize ?? 0)
    }

    @Test func rollsUpSizesWithoutSymlinksOrDuplicateHardLinks() async throws {
        let tree = await FolderScanner().scan(root)
        let expected = try allocated("a/deep/big.bin") + allocated("b/small.bin")
        #expect(tree.size == expected)
        #expect(tree.children.map(\.name).sorted() == ["a", "b"])
        try FileManager.default.removeItem(at: root)
    }

    @Test func newestDateBubblesUp() async throws {
        let future = Date.now.addingTimeInterval(86_400).rounded()
        try FileManager.default.setAttributes([.modificationDate: future], ofItemAtPath: root.appending(path: "a/deep/big.bin").path(percentEncoded: false))
        let tree = await FolderScanner().scan(root)
        #expect(tree.lastModified == future)
        #expect(tree.children.first { $0.name == "a" }?.lastModified == future)
        try FileManager.default.removeItem(at: root)
    }
}

private extension Date {
    func rounded() -> Date { Date(timeIntervalSince1970: timeIntervalSince1970.rounded()) }
}

struct FolderNodeTests {
    let parent = URL(filePath: "/p")

    func file(_ name: String, _ size: Int64, day: Double = 0) -> FolderNode {
        .file(parent.appending(path: name), size: size, lastModified: Date(timeIntervalSince1970: day * 86_400))
    }

    @Test func mergesSmallChildrenIntoOther() {
        let children = [file("big", 1000), file("mid", 500), file("a", 1, day: 9), file("b", 2), file("c", 3)]
        let node = FolderNode.directory(parent, lastModified: nil, children: children, maxChildren: 10, minFraction: 0.1)
        #expect(node.size == 1506)
        #expect(node.children.map(\.name) == ["big", "mid", "3 smaller items"])
        let other = node.children[2]
        #expect(other.isOther && other.otherCount == 3 && other.size == 6)
        #expect(other.lastModified == Date(timeIntervalSince1970: 9 * 86_400))
        #expect(!other.canOpen)
    }

    @Test func keepsSingleLeftoverAsItself() {
        let node = FolderNode.directory(parent, lastModified: nil, children: [file("big", 1000), file("tiny", 1)], minFraction: 0.1)
        #expect(node.children.map(\.name) == ["big", "tiny"])
    }

    @Test func capsChildCount() {
        let children = (1...10).map { file("f\($0)", Int64($0 * 100)) }
        let node = FolderNode.directory(parent, lastModified: nil, children: children, maxChildren: 4, minFraction: 0)
        #expect(node.children.count == 5)
        #expect(node.children.last?.otherCount == 6)
    }
}

struct TreemapLayoutTests {
    let rect = CGRect(x: 0, y: 0, width: 600, height: 400)

    @Test func areasMatchSizesAndFillRect() {
        let sizes: [Double] = (1...50).map { 1000 / pow(Double($0), 1.2) }
        let rects = TreemapLayout.squarify(sizes, in: rect)
        let total = sizes.reduce(0, +)
        for (size, r) in zip(sizes, rects) {
            #expect(abs(Double(r.width * r.height) - size / total * 240_000) < 1)
            #expect(rect.insetBy(dx: -0.01, dy: -0.01).contains(r))
        }
        for i in rects.indices {
            for j in rects.indices where j > i {
                let overlap = rects[i].intersection(rects[j])
                #expect(overlap.isNull || overlap.width * overlap.height < 0.01)
            }
        }
        let ratios = rects.map { max($0.width / $0.height, $0.height / $0.width) }
        #expect(ratios.reduce(0, +) / CGFloat(ratios.count) < 3)
    }

    @Test func edgeCases() {
        #expect(TreemapLayout.squarify([], in: rect).isEmpty)
        #expect(TreemapLayout.squarify([5], in: rect) == [rect])
        #expect(TreemapLayout.squarify([0, -1, 3], in: rect) == [.zero, .zero, rect])
        #expect(TreemapLayout.squarify([1, 2], in: .zero) == [.zero, .zero])
    }
}
