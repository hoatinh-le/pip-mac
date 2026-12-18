import Testing
@testable import PipCore

struct BuddyPaletteTests {

    @Test func sixSwatchesWithTheDefaultBlueAmongThem() {
        #expect(BuddyPalette.swatches.map(\.name) == ["Red", "Blue", "Yellow", "Green", "Purple", "Orange"])
        #expect(BuddyPalette.swatches.contains { $0.hex == BuddyPalette.defaultHex })
        #expect(BuddyPalette.swatches.allSatisfy { BuddyPalette.normalizedHex($0.hex) == $0.hex })
    }

    @Test func hexIsNormalizedOrRejected() {
        #expect(BuddyPalette.normalizedHex("ff4045") == "#FF4045")
        #expect(BuddyPalette.normalizedHex(" #3380ff ") == "#3380FF")
        #expect(BuddyPalette.normalizedHex("#12345") == nil)
        #expect(BuddyPalette.normalizedHex("#GGGGGG") == nil)
        #expect(BuddyPalette.resolvedHex(nil) == BuddyPalette.defaultHex)
        #expect(BuddyPalette.resolvedHex("nonsense") == BuddyPalette.defaultHex)
        #expect(BuddyPalette.resolvedHex("#00df8a") == "#00DF8A")
    }

    @Test func rgbRoundTrip() throws {
        let rgb = try #require(BuddyPalette.rgb(fromHex: "#FF8C33"))
        #expect(BuddyPalette.hex(red: rgb.red, green: rgb.green, blue: rgb.blue) == "#FF8C33")
        #expect(BuddyPalette.hex(red: 2, green: -1, blue: 0.5) == "#FF0080")
    }

    @Test func customColoursStayVisible() {
        let dull = BuddyPalette.clampedForGlow(hue: 0.3, saturation: 0.1, brightness: 0.2)
        #expect(dull.saturation == 0.5 && dull.brightness == 0.7 && dull.hue == 0.3)
        let vivid = BuddyPalette.clampedForGlow(hue: 0.6, saturation: 0.9, brightness: 0.95)
        #expect(vivid.saturation == 0.9 && vivid.brightness == 0.95)
    }
}
