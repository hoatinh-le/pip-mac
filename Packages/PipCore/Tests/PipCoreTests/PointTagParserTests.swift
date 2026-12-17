import Testing
@testable import PipCore

/// Cases 1-4 are the examples from the upstream voice prompt.
struct PointTagParserTests {

    @Test func colorInspectorExample() {
        let result = PointTagParser.parse("you'll want to open the color inspector — it's right up in the top right area of the toolbar. click that and you'll get all the color wheels and curves. [POINT:1100,42:color inspector]")
        #expect(result.coordinate == PointCoordinate(x: 1100, y: 42))
        #expect(result.elementLabel == "color inspector")
        #expect(result.screenNumber == nil)
        #expect(result.spokenText.hasSuffix("color wheels and curves."))
    }

    @Test func pointNoneExample() {
        let result = PointTagParser.parse("html stands for hypertext markup language, it's basically the skeleton of every web page. curious how it connects to the css you're looking at? [POINT:none]")
        #expect(result.coordinate == nil)
        #expect(result.elementLabel == "none")
        #expect(result.spokenText.hasSuffix("you're looking at?"))
    }

    @Test func sourceControlExample() {
        let result = PointTagParser.parse("see that source control menu up top? click that and hit commit, or you can use command option c as a shortcut. [POINT:285,11:source control]")
        #expect(result.coordinate == PointCoordinate(x: 285, y: 11))
        #expect(result.elementLabel == "source control")
    }

    @Test func otherScreenExample() {
        let result = PointTagParser.parse("that's over on your other monitor — see the terminal window? [POINT:400,300:terminal:screen2]")
        #expect(result.coordinate == PointCoordinate(x: 400, y: 300))
        #expect(result.elementLabel == "terminal")
        #expect(result.screenNumber == 2)
        #expect(result.spokenText == "that's over on your other monitor — see the terminal window?")
    }

    @Test func replyWithoutTagIsSpokenUnchanged() {
        let reply = "sure, here's how that works."
        let result = PointTagParser.parse(reply)
        #expect(result == PointTagParseResult(spokenText: reply, coordinate: nil, elementLabel: nil, screenNumber: nil))
    }

    @Test func tagInTheMiddleIsIgnored() {
        let reply = "[POINT:10,20:button] and then some more words"
        let result = PointTagParser.parse(reply)
        #expect(result.coordinate == nil)
        #expect(result.spokenText == reply)
    }

    @Test func spacesAroundTheCommaAreAllowed() {
        let result = PointTagParser.parse("click save. [POINT:10 , 20:save button]")
        #expect(result.coordinate == PointCoordinate(x: 10, y: 20))
        #expect(result.elementLabel == "save button")
    }

    @Test func coordinateWithoutLabel() {
        let result = PointTagParser.parse("right there. [POINT:5,6]")
        #expect(result.coordinate == PointCoordinate(x: 5, y: 6))
        #expect(result.elementLabel == nil)
        #expect(result.spokenText == "right there.")
    }

    @Test func trailingWhitespaceAfterTag() {
        let result = PointTagParser.parse("over here. [POINT:7,8:menu]  \n")
        #expect(result.coordinate == PointCoordinate(x: 7, y: 8))
        #expect(result.spokenText == "over here.")
    }

    @Test func labelIsTrimmedBeforeScreenNumber() {
        let result = PointTagParser.parse("multi\nline reply. [POINT:1,2:save button :screen3]")
        #expect(result.elementLabel == "save button")
        #expect(result.screenNumber == 3)
        #expect(result.spokenText == "multi\nline reply.")
    }
}
