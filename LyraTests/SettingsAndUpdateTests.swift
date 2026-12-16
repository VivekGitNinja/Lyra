import XCTest
@testable import Lyra

final class SettingsAndUpdateTests: XCTestCase {

    func testScenesApplyExpectedCombos() {
        let settings = SettingsStore.shared
        settings.applyScene(.party)
        XCTAssertEqual(settings.visualizerStyle, .spectrumRing)
        XCTAssertEqual(settings.visualizerColorMode, .rainbow)
        XCTAssertEqual(settings.glowEffect, .meteor)
        XCTAssertEqual(settings.lyricStyle, .bounce)

        settings.applyScene(.focus)
        XCTAssertEqual(settings.visualizerStyle, .wave)
        XCTAssertEqual(settings.visualizerColorMode, .mono)
        XCTAssertFalse(settings.showLyrics)

        settings.applyScene(.sleep)
        XCTAssertEqual(settings.visualizerStyle, .starfield)
        XCTAssertEqual(settings.glowEffect, .starlight)
        XCTAssertEqual(settings.animationMode, .idle)
    }

    func testCyclingWrapsAround() {
        let settings = SettingsStore.shared
        settings.visualizerStyle = VisualizerStyle.allCases.last!
        settings.cycleVisualizer()
        XCTAssertEqual(settings.visualizerStyle, VisualizerStyle.allCases.first)

        settings.glowEffect = GlowEffect.allCases.last!
        settings.cycleGlowEffect()
        XCTAssertEqual(settings.glowEffect, GlowEffect.allCases.first)
    }

    func testVersionComparison() {
        XCTAssertTrue(UpdateChecker.isNewer("3.0.1", than: "3.0.0"))
        XCTAssertTrue(UpdateChecker.isNewer("3.1.0", than: "3.0.9"))
        XCTAssertTrue(UpdateChecker.isNewer("4.0.0", than: "3.9.9"))
        XCTAssertFalse(UpdateChecker.isNewer("3.0.0", than: "3.0.0"))
        XCTAssertFalse(UpdateChecker.isNewer("2.9.9", than: "3.0.0"))
        XCTAssertTrue(UpdateChecker.isNewer("3.0.0.1", than: "3.0.0"))
    }

    func testAllStylesHaveDisplayNames() {
        for style in VisualizerStyle.allCases { XCTAssertFalse(style.displayName.isEmpty) }
        for effect in GlowEffect.allCases { XCTAssertFalse(effect.displayName.isEmpty) }
        for style in LyricStyle.allCases { XCTAssertFalse(style.displayName.isEmpty) }
        XCTAssertEqual(VisualizerStyle.allCases.count, 10)
        XCTAssertEqual(GlowEffect.allCases.count, 10)
        XCTAssertEqual(LyricStyle.allCases.count, 6)
    }
}
