import XCTest
@testable import NeulboMediaInfo

final class MediaFieldFormattingTests: XCTestCase {
    func testDurationFormatsMediaInfoMillisecondsWithoutChangingRawValue() {
        let field = makeField(key: "Duration", value: .number("2283715"))

        XCTAssertEqual(field.value, "38 min 3.715 s")
        XCTAssertEqual(field.rawValue, .number("2283715"))
    }

    func testBitrateUsesDecimalBitUnits() {
        let field = makeField(key: "OverallBitRate", value: .number("101452524"))

        XCTAssertEqual(field.value, "101.45 Mb/s")
        XCTAssertEqual(field.rawValue, .number("101452524"))
    }

    func testSamplingRateAndDimensionsIncludeUnits() {
        XCTAssertEqual(makeField(key: "SamplingRate", value: .number("48000")).value, "48 kHz")
        XCTAssertEqual(makeField(key: "Width", value: .number("1920")).value, "1920 px")
        XCTAssertEqual(makeField(key: "Height", value: .number("1080")).value, "1080 px")
    }

    func testFrameRateAndBitDepthIncludeUnits() {
        XCTAssertEqual(makeField(key: "FrameRate", value: .number("29.97")).value, "29.97 fps")
        XCTAssertEqual(makeField(key: "BitDepth", value: .number("24")).value, "24-bit")
    }

    func testFileSizeUsesByteCountFormattingAndPreservesSourceValue() {
        let field = makeField(key: "FileSize", value: .number("28961081344"))

        XCTAssertNotEqual(field.value, "28961081344")
        XCTAssertTrue(field.value.contains("B"), "Expected a byte unit in: \\(field.value)")
        XCTAssertEqual(field.rawValue, .number("28961081344"))
    }

    func testNonNumericAndUnknownValuesRemainUnchanged() {
        XCTAssertEqual(makeField(key: "Format", value: .string("ProRes 422 LT")).value, "ProRes 422 LT")
        XCTAssertEqual(makeField(key: "CustomVendorField", value: .string("Vendor Value")).value, "Vendor Value")
    }

    private func makeField(key: String, value: MediaJSONValue) -> MediaField {
        MediaField(key: key, label: key, rawValue: value, priority: 0, group: "Overview")
    }
}
