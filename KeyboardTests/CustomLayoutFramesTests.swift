import CoreGraphics
import KeyboardCore
import XCTest

final class CustomLayoutFramesTests: XCTestCase {
    /// A custom letters page with no Q, a copy of delete with its own id, and the original delete gone.
    private func custom() -> KeyboardLayout {
        var layouts = CustomLayouts()
        for row in layouts.letters.indices { layouts.letters[row].removeAll { $0.id == "q" || $0.id == "backspace" } }
        layouts.letters[2].append(BuiltInKey.delete.key.changing(width: 2).copyWithID("custom.delete"))
        return layouts.layout(for: .letters)!
    }

    func testPageFramesFollowKeysWhoseIDsAreCustom() throws {
        let frames = try XCTUnwrap(PageKeyFrames.make(letters: custom(), size: CGSize(width: 430, height: 300),
                                                      spacing: 4, showsNumberRow: false, numberRowGap: 0))
        XCTAssertEqual(frames.all["backspace"], frames.delete, "borrowed under the standard id")
        XCTAssertNotNil(frames.all["custom.delete"])
        XCTAssertNil(frames.all["q"])
        // The emoji search keyboard measures from the top key when Q is gone.
        XCTAssertEqual(frames.topKey?.minY, frames.all.values.map(\.minY).min())
    }

    func testRepairedPageAlwaysHasTheFramesTheOtherPagesNeed() {
        var layouts = CustomLayouts()
        layouts.letters = [layouts.letters[0]]
        XCTAssertNotNil(PageKeyFrames.make(letters: layouts.layout(for: .letters)!, size: CGSize(width: 430, height: 300),
                                           spacing: 4, showsNumberRow: true, numberRowGap: 8, pageHeight: 340))
    }
}

private extension Key {
    func copyWithID(_ id: String) -> Key {
        Key(id: id, label: label, spokenName: spokenName, action: action, category: category, width: width)
    }
}
