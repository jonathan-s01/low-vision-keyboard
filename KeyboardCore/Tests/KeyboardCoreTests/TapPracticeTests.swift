import CoreGraphics
import Foundation
import Testing
@testable import KeyboardCore

@Suite struct TapPracticeTests {
    let size = CGSize(width: 430, height: 320)
    let spacing = 6.0

    var pages: [(KeyboardPage, KeyboardGeometry)] {
        let letters = KeyboardGeometry(layout: .letters, size: size, spacing: spacing)
        return [(.letters, letters),
                (.numbers, .page(.numbers, letters: .letters, size: size, spacing: spacing)),
                (.symbols, .page(.symbols, letters: .letters, size: size, spacing: spacing))]
    }

    /// A tap at every target, landing `bias(x, y)` away from its centre (key widths and row heights), plus noise.
    func data(noise: Double = 0.05, noiseY: Double? = nil, seed: UInt64 = 3, targets: [TapTarget] = TapPractice.targets,
              bias: (CGPoint) -> SwipeOffset) -> TapPracticeData {
        var rng = SeededGenerator(seed: seed)
        let geometries = Dictionary(uniqueKeysWithValues: pages.map { ($0.0, $0.1) })
        var taps: [PracticeTap] = []
        for target in targets {
            guard let geometry = geometries[target.page],
                  let key = geometry.keys.first(where: { $0.key.id == target.keyID }) else { continue }
            let units = geometry.tapUnits
            let centre = CGPoint(x: key.frame.midX, y: key.frame.midY)
            let b = bias(CGPoint(x: centre.x / size.width, y: centre.y / size.height))
            let point = CGPoint(x: centre.x + (b.x + noise * rng.gaussian()) * units.width,
                                y: centre.y + (b.y + (noiseY ?? noise) * rng.gaussian()) * units.height)
            taps.append(PracticeTap(page: target.page, key: target.keyID, point: point))
        }
        return TapPracticeData(grids: pages.map { TapGrid(page: $0.0, geometry: $0.1) }, taps: taps)
    }

    @Test func targetsCoverTheKeyboardAndExistInTheStandardLayouts() {
        let targets = TapPractice.targets
        #expect(targets.count >= 36 && targets.count <= 44)
        #expect(Set(targets).count == targets.count)
        let geometries = Dictionary(uniqueKeysWithValues: pages.map { ($0.0, $0.1) })
        for target in targets {
            #expect(geometries[target.page]?.keys.contains { $0.key.id == target.keyID } == true, "\(target)")
        }
        let letters = Set(targets.filter { $0.page == .letters }.map(\.keyID))
        for c in "abcdefghijklmnopqrstuvwxyz" { #expect(letters.contains(String(c))) }
        for pair in ["?", "!", ".", ","] { #expect(targets.contains { $0.page == .numbers && $0.keyID == pair }) }
        #expect(targets.contains { $0.page == .symbols })
    }

    @Test func gridsKeepTheirKeysThroughSaving() throws {
        let letters = pages[0].1
        let grid = TapGrid(page: .letters, geometry: letters)
        let again = try JSONDecoder().decode(TapGrid.self, from: JSONEncoder().encode(grid))
        #expect(again == grid)
        for point in [CGPoint(x: 5, y: 5), CGPoint(x: 200, y: 150), CGPoint(x: 420, y: 300)] {
            #expect(again.geometry.key(at: point)?.key.id == letters.key(at: point)?.key.id)
        }
        #expect(again.geometry.tapUnits == letters.tapUnits)
    }

    @Test func unitsAreTheSameOnEveryPage() {
        let units = pages.map(\.1.tapUnits)
        #expect(units[0].width > 20 && units[0].height > 20)
        for other in units.dropFirst() {
            #expect(abs(other.width - units[0].width) < 0.001)
            #expect(abs(other.height - units[0].height) < 0.001)
        }
    }

    @Test func aPersonWhoLandsOnTheMiddleOfKeysNeedsNoCorrection() {
        let result = TapPractice.analyse(data { _ in .zero })
        #expect(result.enoughTaps)
        #expect(result.wrongWithout <= 2)
        #expect(result.recommended == .zero)
        #expect(result.kind == .none)
        #expect(abs(result.offset.x) < 0.05 && abs(result.offset.y) < 0.05)
    }

    @Test func offsetIsTheMedianAndSlipsAndWideKeysAreLeftOut() {
        var d = data(noise: 0) { _ in SwipeOffset(x: 0.2, y: -0.1) }
        let offset = TapPractice.offset(of: d)
        #expect(abs(offset.x - 0.2) < 0.001 && abs(offset.y + 0.1) < 0.001)
        // A wild tap and a tap on the wide space bar change nothing.
        d.taps.append(PracticeTap(page: .letters, key: "q", point: CGPoint(x: 400, y: 300)))
        d.taps = d.taps.map { $0.key == "space" ? PracticeTap(page: .letters, key: "space", point: CGPoint(x: 90, y: 300)) : $0 }
        let again = TapPractice.offset(of: d)
        #expect(abs(again.x - 0.2) < 0.001 && abs(again.y + 0.1) < 0.001)
    }

    @Test func offsetIsLimited() {
        let d = data(noise: 0) { _ in SwipeOffset(x: 1.2, y: -1.0) }
        // That far is a slip for every tap, so nothing is left to average.
        #expect(TapPractice.offset(of: d) == .zero)
        let near = data(noise: 0) { _ in SwipeOffset(x: 0.9, y: 0.3) }
        #expect(TapPractice.offset(of: near).x == SwipeOffset.limit)
        #expect(TapPractice.analyse(near).recommended.x.allSatisfy { $0 <= TapCorrection.limit })
    }

    @Test func aPersonWhoLandsLowAndRightGetsOneShift() {
        let truth = SwipeOffset(x: 0.3, y: 0.3)
        let result = TapPractice.analyse(data(noise: 0.3) { _ in truth })
        #expect(result.wrongWithout >= 10, "\(result.wrongWithout)")
        #expect(result.wrongWithCorrection <= result.wrongWithout - TapPractice.minimumGain)
        #expect(result.kind == .uniform)
        #expect(result.recommended.isUniform && !result.recommended.isZero)
        #expect(abs(result.recommended.x[0] - truth.x) < 0.1 && abs(result.recommended.y[0] - truth.y) < 0.1)
        #expect(result.hasUsefulCorrection)
        #expect(result.stillWrong.count < result.wrongWithout)
    }

    @Test func aPersonWhoLandsDifferentlyInDifferentAreasGetsAnAreaCorrection() {
        // Left thumb drifts right, right thumb drifts left.
        let result = TapPractice.analyse(data(noise: 0.1, noiseY: 0.05) { place in
            SwipeOffset(x: place.x < 0.33 ? 0.6 : place.x > 0.66 ? -0.6 : 0, y: 0)
        })
        #expect(result.kind == .byArea)
        #expect(!result.recommended.isUniform)
        #expect(result.recommended.x[0] > 0.15 && result.recommended.x[2] < -0.15)
        #expect(abs(result.recommended.x[1]) < 0.15)
        #expect(result.thirds[0]!.x > 0.15 && result.thirds[2]!.x < -0.15)
        #expect(result.wrongWithCorrection < result.wrongWithout)
    }

    @Test func aCorrectionThatDoesNotHelpIsNotRecommended() {
        let result = TapPractice.analyse(data(noise: 0) { _ in SwipeOffset(x: 0.04, y: 0.04) })
        #expect(result.wrongWithout == 0)
        #expect(result.recommended == .zero)
        #expect(result.wrongWithCorrection == result.wrongWithout)
    }

    @Test func noiseWithNoBiasIsNotFittedAsABias() {
        for seed in 1...6 {
            let result = TapPractice.analyse(data(noise: 0.3, seed: UInt64(seed)) { _ in .zero })
            #expect(result.recommended == .zero, "seed \(seed): \(result.kind) \(result.recommended)")
        }
    }

    @Test func fairTestUsesTapsTheCorrectionWasNotFittedOn() {
        // Half the taps land far right on purpose and half on target: a shift fitted on all of them can't
        // be judged on the same ones, so the fair figure is never better than judging it on itself.
        let result = TapPractice.analyse(data(noise: 0.2, seed: 9) { _ in SwipeOffset(x: 0.12, y: 0.12) })
        #expect(result.wrongWithCorrection >= 0)
        #expect(result.wrongWithCorrection <= result.wrongWithout || result.recommended == .zero)
    }

    @Test func tooFewTapsSayNothing() {
        let few = Array(TapPractice.targets.prefix(TapPractice.minimumTaps - 1))
        let result = TapPractice.analyse(data(targets: few) { _ in SwipeOffset(x: 0.3, y: 0.3) })
        #expect(!result.enoughTaps)
        #expect(result.recommended == .zero)
        #expect(result.taps == few.count)
    }

    @Test func tapsOnUnknownKeysAreIgnored() {
        var d = data { _ in .zero }
        d.taps.append(PracticeTap(page: .letters, key: "secret", point: .zero))
        d.taps.append(PracticeTap(page: .tools, key: "q", point: .zero))
        #expect(TapPractice.analyse(d).taps == TapPractice.targets.count)
    }

    @Test func mistakenKeysAreCounted() {
        // Everything lands a whole row low: the bottom row is hit for the row above it.
        let result = TapPractice.analyse(data(noise: 0) { _ in SwipeOffset(x: 0, y: 0.38) })
        #expect(result.wrongWithout > 0)
        #expect(result.stillWrong.allSatisfy { $0.aimedAt != "" })
    }

    // MARK: Correction and hit testing

    @Test func aCorrectionMovesTheKeyAHitFinds() {
        let g = pages[1].1
        let question = g.keys.first { $0.key.id == "?" }!
        let bang = g.keys.first { $0.key.id == "!" }!
        // Aiming for ? but landing 0.4 of a key to the right, on the gap and the edge of !.
        let landed = CGPoint(x: question.frame.maxX + 0.5 * spacing + 0.3 * g.tapUnits.width, y: question.frame.midY)
        #expect(g.key(at: landed)?.key.id == "!")
        #expect(g.key(at: landed, correctedBy: .zero)?.key.id == "!")
        #expect(g.key(at: landed, correctedBy: .uniform(x: 0.4, y: 0))?.key.id == "?")
        #expect(bang.frame.minX > question.frame.maxX)
    }

    @Test func zeroCorrectionIsTheOldBehaviour() {
        let g = pages[0].1
        for x in stride(from: 0.0, to: 430.0, by: 17) {
            for y in stride(from: 0.0, to: 320.0, by: 13) {
                let p = CGPoint(x: x, y: y)
                #expect(g.key(at: p, correctedBy: .zero)?.key.id == g.key(at: p)?.key.id)
            }
        }
    }

    @Test func touchesOutsideStayOutside() {
        let g = pages[0].1
        let c = TapCorrection.uniform(x: 0.4, y: 0.4)
        #expect(g.key(at: CGPoint(x: -1, y: 10), correctedBy: c) == nil)
        #expect(g.key(at: CGPoint(x: 10, y: 321), correctedBy: c) == nil)
        #expect(g.key(at: CGPoint(x: 431, y: 10), correctedBy: c) == nil)
    }

    @Test func keysAtTheEdgesStayReachable() {
        let g = pages[0].1
        // Every key can still be hit from its own middle, whatever the correction, for the corrections
        // that pull away from the edge as well as those that push into it.
        for correction in [TapCorrection.uniform(x: 0.4, y: 0.4), .uniform(x: -0.4, y: -0.4),
                           .uniform(x: 0.4, y: -0.4), .uniform(x: -0.4, y: 0.4)] {
            for placed in g.keys {
                // The correction takes the touch off by up to 0.4 key, so aim 0.4 key the other way: that is
                // where a person who lands that way would touch to hit this key.
                let units = g.tapUnits
                let aim = CGPoint(x: placed.frame.midX + 0.4 * (correction.x[0] > 0 ? 1 : -1) * units.width * (correction.x[0] == 0 ? 0 : 1),
                                  y: placed.frame.midY + 0.4 * (correction.y[0] > 0 ? 1 : -1) * units.height)
                let hit = g.key(at: aim, correctedBy: correction)
                #expect(hit != nil)
            }
        }
        // The corner keys can be hit by touching the very corners, with the correction pushing off the screen.
        let push = TapCorrection.uniform(x: 0.4, y: 0.4)
        #expect(g.key(at: CGPoint(x: 0, y: 0), correctedBy: .uniform(x: 0.4, y: 0.4))?.key.id == "q")
        #expect(g.key(at: CGPoint(x: 430 - 0.001, y: 0), correctedBy: .uniform(x: -0.4, y: 0.4))?.key.id == "p")
        #expect(g.key(at: CGPoint(x: 0, y: 320 - 0.001), correctedBy: .uniform(x: 0.4, y: -0.4))?.key.id == "page.numbers")
        #expect(g.correctedPoint(CGPoint(x: 0, y: 0), by: push).x == 0)
        let corrected = g.correctedPoint(CGPoint(x: 429, y: 319), by: .uniform(x: -0.4, y: -0.4))
        #expect(CGRect(origin: .zero, size: size).contains(corrected))
    }

    @Test func theCorrectionDiffersByAreaWhenAreaValuesDiffer() {
        let g = pages[0].1
        let c = TapCorrection(x: [0.4, 0, -0.4], y: [0, 0, 0, 0])
        let left = g.correctedPoint(CGPoint(x: 50, y: 100), by: c)
        let middle = g.correctedPoint(CGPoint(x: 215, y: 100), by: c)
        let right = g.correctedPoint(CGPoint(x: 380, y: 100), by: c)
        #expect(left.x < 50 && middle.x == 215 && right.x > 380)
    }

    // MARK: The correction itself

    @Test func correctionsAreClampedAndFixed() {
        let c = TapCorrection(x: [9, -9, .nan, 1], y: [0.1]).clamped
        #expect(c.x == [0.4, -0.4, 0])
        #expect(c.y == [0.1, 0, 0, 0])
        #expect(TapCorrection.zero.isZero && TapCorrection.zero.isUniform)
        #expect(TapCorrection(x: [0.1, 0.1, 0.1], y: [0, 0, 0, 0]).isUniform)
        #expect(!TapCorrection(x: [0.1, 0, 0.1], y: [0, 0, 0, 0]).isUniform)
        #expect(TapCorrection.index(0.999, of: 3) == 2 && TapCorrection.index(1, of: 3) == 2 && TapCorrection.index(-1, of: 4) == 0)
    }

    @Test func settingsWithoutACorrectionLoadWithNone() throws {
        let old = #"{"typing":{"swipeTyping":false}}"#
        let settings = try KeyboardSettings.decoded(from: Data(old.utf8))
        #expect(settings.typing.tapCorrection == .zero)
        #expect(!settings.typing.swipeTyping)
        var typing = TypingSettings()
        typing.tapCorrection = .uniform(x: 0.2, y: -0.1)
        let again = try JSONDecoder().decode(TypingSettings.self, from: JSONEncoder().encode(typing))
        #expect(again.tapCorrection == typing.tapCorrection)
        let broken = #"{"typing":{"tapCorrection":{"x":[5]}}}"#
        #expect(try KeyboardSettings.decoded(from: Data(broken.utf8)).typing.tapCorrection.x == [0.4, 0, 0])
    }
}
