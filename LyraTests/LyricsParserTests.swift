import XCTest
@testable import Lyra

final class LyricsParserTests: XCTestCase {

    func testParsesLinesWithWordTimings() {
        let lrc = """
        [00:01.00]Hello world again
        [00:05.50]Second line here
        """
        let lines = LyricsParser.parse(lrc: lrc)
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0].startTime, 1.0, accuracy: 0.001)
        XCTAssertEqual(lines[0].words.count, 3)
        XCTAssertEqual(lines[0].text, "Hello world again")
        // Words are ordered and stay inside the line span.
        XCTAssertLessThan(lines[0].words[0].startTime, lines[0].words[1].startTime)
        XCTAssertEqual(lines[0].words[2].endTime, 5.5, accuracy: 0.001)
    }

    func testStripsEnhancedWordTagsAndSkipsMetadata() {
        let lrc = """
        [ti:Some Title]
        [00:02.00]<00:02.00>Word <00:02.50>by word
        [00:04.00]
        """
        let lines = LyricsParser.parse(lrc: lrc)
        XCTAssertEqual(lines.count, 1)
        XCTAssertEqual(lines[0].text, "Word by word")
    }

    func testSortsOutOfOrderLines() {
        let lrc = """
        [00:10.00]Later
        [00:03.00]Earlier
        """
        let lines = LyricsParser.parse(lrc: lrc)
        XCTAssertEqual(lines.map { $0.text }, ["Earlier", "Later"])
    }

    func testEmptyInputGivesNoLines() {
        XCTAssertTrue(LyricsParser.parse(lrc: "").isEmpty)
        XCTAssertTrue(LyricsParser.parse(lrc: "no timestamps here").isEmpty)
    }
}
