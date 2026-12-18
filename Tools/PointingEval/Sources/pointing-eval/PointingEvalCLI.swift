//
//  PointingEvalCLI.swift
//  pointing-eval (M3.6)
//
//  pointing-eval capture  --cases DIR [--question Q] [--name N] [--delay S]
//  pointing-eval run      --cases DIR --provider local|anthropic --model ID
//                         [--base-url URL] [--modes raw,snap,marks] [--limit N] [--out FILE]
//  pointing-eval show     --cases DIR --id CASE   (draws the target box, opens Preview)
//  pointing-eval list     --cases DIR
//
//  Uses the same prompt, mapping, snapping and marks code as the app (PipCore).
//  Terminal needs Screen Recording and Accessibility permission for capture.
//

import AppKit
import ApplicationServices
import Foundation
import PipCore
import Security

@main
@MainActor
struct PointingEvalCLI {
    static func main() async {
        var arguments = Array(CommandLine.arguments.dropFirst())
        guard let command = arguments.first else { return usage() }
        arguments.removeFirst()
        let options = Options(arguments)
        let casesFolder = URL(fileURLWithPath: options["cases"] ?? "evals/pointing/local", isDirectory: true)
        do {
            switch command {
            case "capture": try await Capture.run(casesFolder: casesFolder, options: options)
            case "run": try await EvalRunner.run(casesFolder: casesFolder, options: options)
            case "show": try Show.run(casesFolder: casesFolder, options: options)
            case "list": try Show.list(casesFolder: casesFolder)
            default: usage()
            }
        } catch {
            FileHandle.standardError.write(Data("❌ \(error)\n".utf8))
            exit(1)
        }
    }

    static func usage() {
        print("""
        usage:
          pointing-eval capture --cases DIR [--question Q] [--name N] [--delay 5]
          pointing-eval run --cases DIR --provider local|anthropic --model ID [--base-url URL] [--modes raw,snap,marks] [--limit N] [--out FILE]
          pointing-eval show --cases DIR --id CASE
          pointing-eval list --cases DIR
        """)
    }
}

struct Options {
    private var values: [String: String] = [:]

    init(_ arguments: [String]) {
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            if argument.hasPrefix("--") {
                let key = String(argument.dropFirst(2))
                if index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") {
                    values[key] = arguments[index + 1]
                    index += 1
                } else {
                    values[key] = "true"
                }
            }
            index += 1
        }
    }

    subscript(key: String) -> String? { values[key] }
}

struct EvalError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

enum CaseStore {
    static func casesFile(_ folder: URL) -> URL { folder.appendingPathComponent("cases.jsonl") }

    static func load(_ folder: URL) throws -> [PointingEvalCase] {
        let text = (try? String(contentsOf: casesFile(folder), encoding: .utf8)) ?? ""
        return try text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.map {
            try JSONDecoder().decode(PointingEvalCase.self, from: Data($0.utf8))
        }
    }

    static func append(_ evalCase: PointingEvalCase, to folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let line = String(decoding: try encoder.encode(evalCase), as: UTF8.self) + "\n"
        let file = casesFile(folder)
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try handle.close()
        } else {
            try line.write(to: file, atomically: true, encoding: .utf8)
        }
    }
}

enum ImageTools {
    /// Scales to at most 1280 px on the long side and encodes JPEG 0.8, like the app.
    static func appSizedJPEG(fromFile url: URL) throws -> (data: Data, width: Int, height: Int) {
        guard let rep = NSBitmapImageRep(data: try Data(contentsOf: url)), let image = rep.cgImage else {
            throw EvalError("could not read the screenshot")
        }
        let scale = min(1.0, 1280.0 / Double(max(image.width, image.height)))
        let width = Int((Double(image.width) * scale).rounded()), height = Int((Double(image.height) * scale).rounded())
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw EvalError("could not scale the screenshot")
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let scaled = context.makeImage(),
              let jpeg = NSBitmapImageRep(cgImage: scaled).representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else {
            throw EvalError("could not encode the screenshot")
        }
        return (jpeg, width, height)
    }

    /// Draws a box (AppKit global rect) on a case's screenshot.
    static func drawBox(_ rect: EvalRect, on evalCase: PointingEvalCase, imageData: Data) -> Data? {
        guard let rep = NSBitmapImageRep(data: imageData), let image = rep.cgImage,
              let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let scaleX = Double(image.width) / evalCase.display.width, scaleY = Double(image.height) / evalCase.display.height
        // CGContext is bottom-left origin like AppKit: no flip needed.
        let box = CGRect(x: (rect.x - evalCase.display.x) * scaleX, y: (rect.y - evalCase.display.y) * scaleY,
                         width: rect.width * scaleX, height: rect.height * scaleY).insetBy(dx: -3, dy: -3)
        context.setStrokeColor(CGColor(red: 0, green: 0.9, blue: 0.2, alpha: 1))
        context.setLineWidth(3)
        context.stroke(box)
        guard let boxed = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: boxed).representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }
}

// MARK: - capture

@MainActor
enum Capture {
    static func run(casesFolder: URL, options: Options) async throws {
        guard AXIsProcessTrusted() else {
            throw EvalError("Terminal needs Accessibility: System Settings › Privacy & Security › Accessibility › turn on Terminal, then run again.")
        }
        try FileManager.default.createDirectory(at: casesFolder.appendingPathComponent("images"), withIntermediateDirectories: true)
        let question = options["question"] ?? prompt("Question to ask Pip (e.g. how do I export this as a PDF?): ")
        let name = options["name"] ?? prompt("Name of the element that answers it (e.g. Export): ")
        guard !question.isEmpty, !name.isEmpty else { throw EvalError("question and element name are both needed") }
        let delay = Int(options["delay"] ?? "") ?? 5

        print("Switch to the app and HOVER the mouse over \"\(name)\". Capturing in", terminator: "")
        for second in stride(from: delay, to: 0, by: -1) {
            print(" \(second)…", terminator: "")
            fflush(stdout)
            try await Task.sleep(nanoseconds: 1_000_000_000)
        }
        print("")

        let mouse = NSEvent.mouseLocation
        let screens = NSScreen.screens
        guard let screenIndex = screens.firstIndex(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? (screens.isEmpty ? nil : 0) else {
            throw EvalError("no screen found")
        }
        let screenFrame = screens[screenIndex].frame
        let app = NSWorkspace.shared.frontmostApplication?.localizedName ?? "Unknown"

        // The accessibility snapshot first (a screenshot does not change it).
        let hovered = AXInspector.labelledElement(atAppKitPoint: mouse)
        let snapshot = AXInspector.inspectFrontmostApp(timeBudget: 1.0, nodeBudget: 5000)
        // Chromium exposes some controls several times; keep one of each.
        var seen = Set<String>()
        let elements = snapshot.candidates.map { EvalElement(label: $0.label, role: $0.role, frame: EvalRect($0.frame)) }.filter { element in
            let key = "\(element.label)|\(element.role)|\(Int(element.frame.x))|\(Int(element.frame.y))|\(Int(element.frame.width))|\(Int(element.frame.height))"
            return seen.insert(key).inserted
        }

        let fullShot = FileManager.default.temporaryDirectory.appendingPathComponent("pip-eval-shot.png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", "-D", "\(screenIndex + 1)", "-t", "png", fullShot.path]
        try process.run()
        process.waitUntilExit()
        defer { try? FileManager.default.removeItem(at: fullShot) }
        guard process.terminationStatus == 0 else {
            throw EvalError("screencapture failed: give Terminal Screen Recording permission (System Settings › Privacy & Security › Screen & System Audio Recording).")
        }
        let shot = try ImageTools.appSizedJPEG(fromFile: fullShot)

        // Ground truth: the hovered element if it is the one named; else the
        // element with exactly that name (the user picks when there are several).
        let wanted = name.lowercased()
        let exact = elements.filter { $0.label.lowercased() == wanted && Snapper.targetRoles.contains($0.role) }
        let named = exact.isEmpty
            ? elements.filter { Snapper.labelSimilarity(name, $0.label) == 1 && Snapper.targetRoles.contains($0.role) }
            : exact
        let target: EvalElement
        if let hovered, Snapper.labelSimilarity(name, hovered.label) == 1 {
            target = hovered
        } else if named.count == 1 {
            target = named[0]
        } else if !named.isEmpty {
            let topLeftY = { (element: EvalElement) in Int(screenFrame.maxY - element.frame.y - element.frame.height) }
            print("Several elements are called \"\(name)\":")
            for (index, element) in named.enumerated() {
                print("  \(index + 1). \"\(element.label)\" \(element.role) at x \(Int(element.frame.x - screenFrame.minX)), y \(topLeftY(element)) (from the top-left), \(Int(element.frame.width))×\(Int(element.frame.height)) pt")
            }
            let choice = Int(options["pick"] ?? prompt("Which one? Number: ")) ?? 0
            guard (1...named.count).contains(choice) else { throw EvalError("no element picked; nothing saved") }
            target = named[choice - 1]
        } else if let hovered {
            print("⚠️  The mouse was over \"\(hovered.label)\" (\(hovered.role)), not \"\(name)\". Using it anyway; check with show, or capture again.")
            target = hovered
        } else {
            throw EvalError("nothing called \"\(name)\" was found and the mouse was not over an element. Hover the element and try again.")
        }

        let id = slug(app) + "-" + String(Int(Date().timeIntervalSince1970 * 1000))
        let imagePath = "images/\(id).jpg"
        try shot.data.write(to: casesFolder.appendingPathComponent(imagePath))
        let evalCase = PointingEvalCase(
            id: id, app: app, question: question, targetName: name, image: imagePath,
            display: EvalRect(x: screenFrame.minX, y: screenFrame.minY, width: screenFrame.width, height: screenFrame.height),
            screenshotWidth: shot.width, screenshotHeight: shot.height,
            target: target.frame, elements: elements,
            capturedAt: ISO8601DateFormatter().string(from: Date()))
        try CaseStore.append(evalCase, to: casesFolder)
        let count = (try? CaseStore.load(casesFolder).count) ?? 0
        print("✅ Case \(count) saved: \(app) · \"\(question)\" → \"\(target.label)\" (\(target.role), \(Int(target.frame.width))×\(Int(target.frame.height)) pt) · \(elements.count) elements · id \(id)")
    }

    private static func prompt(_ text: String) -> String {
        print(text, terminator: "")
        fflush(stdout)
        return readLine()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private static func slug(_ text: String) -> String {
        let lowered = text.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" }
        return String(lowered).split(separator: "-").joined(separator: "-")
    }
}

// MARK: - show / list

@MainActor
enum Show {
    static func run(casesFolder: URL, options: Options) throws {
        let cases = try CaseStore.load(casesFolder)
        guard let id = options["id"], let evalCase = cases.first(where: { $0.id == id || $0.id.hasSuffix(id) }) else {
            throw EvalError("give --id (see: pointing-eval list)")
        }
        let image = try Data(contentsOf: casesFolder.appendingPathComponent(evalCase.image))
        guard let boxed = ImageTools.drawBox(evalCase.target, on: evalCase, imageData: image) else { throw EvalError("could not draw") }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pip-eval-\(evalCase.id).jpg")
        try boxed.write(to: url)
        print("\(evalCase.app) · \"\(evalCase.question)\" → \(evalCase.targetName) (green box)")
        NSWorkspace.shared.open(url)
    }

    static func list(casesFolder: URL) throws {
        for (index, evalCase) in try CaseStore.load(casesFolder).enumerated() {
            print("\(index + 1). \(evalCase.id) · \(evalCase.app) · \"\(evalCase.question)\" → \(evalCase.targetName)")
        }
    }
}

// MARK: - run

@MainActor
enum EvalRunner {
    struct Attempt: Codable {
        let caseID: String
        let mode: String
        let answer: String
        let x: Double?
        let y: Double?
        let hit: Bool
        let seconds: Double
    }

    static func run(casesFolder: URL, options: Options) async throws {
        var cases = try CaseStore.load(casesFolder)
        if let limit = Int(options["limit"] ?? "") { cases = Array(cases.prefix(limit)) }
        guard !cases.isEmpty else { throw EvalError("no cases in \(CaseStore.casesFile(casesFolder).path)") }
        guard let model = options["model"] else { throw EvalError("give --model") }
        let providerName = options["provider"] ?? "local"
        let provider: VisionChatProvider
        let kind: ProviderKind
        switch providerName {
        case "local":
            provider = OpenAICompatibleClient(baseURL: options["base-url"] ?? "http://localhost:11434/v1")
            kind = .openAICompatible
        case "anthropic":
            provider = AnthropicClient(apiKey: try anthropicKey())
            kind = .anthropic
        default:
            throw EvalError("--provider is local or anthropic")
        }
        let convention = ModelCatalog.bundled.capabilities(provider: kind, modelID: model)?.coordinateConvention ?? .screenshotPixels
        let modes = (options["modes"] ?? "raw,snap,marks").split(separator: ",").compactMap { PointingEvalMode(rawValue: String($0)) }
        let setup = "\(providerName == "local" ? "Fully local" : "One key – Anthropic") · \(model)"
        print("Running \(cases.count) cases × \(modes.map(\.rawValue).joined(separator: "/")) on \(setup) (coordinates: \(convention))")

        var attempts: [Attempt] = []
        var summaries: [PointingEvalSummary] = []
        for mode in modes {
            var hits = 0
            var times: [Double] = []
            for (index, evalCase) in cases.enumerated() {
                let attempt = try await runOne(evalCase, mode: mode, model: model, provider: provider, convention: convention, casesFolder: casesFolder)
                attempts.append(attempt)
                times.append(attempt.seconds)
                if attempt.hit { hits += 1 }
                print("[\(mode.rawValue) \(index + 1)/\(cases.count)] \(attempt.hit ? "✅" : "❌") \(evalCase.app) · \(evalCase.targetName) · \(String(format: "%.1f", attempt.seconds)) s")
            }
            summaries.append(PointingEvalSummary(setup: setup, mode: mode, hits: hits, total: cases.count,
                                                 medianSeconds: PointingEvalSummary.median(times)))
        }

        let table = PointingEvalSummary.markdownTable(summaries)
        print("\n" + table)
        let stamp = ISO8601DateFormatter().string(from: Date()).prefix(16).replacingOccurrences(of: ":", with: "")
        let resultsFolder = casesFolder.appendingPathComponent("results", isDirectory: true)
        try FileManager.default.createDirectory(at: resultsFolder, withIntermediateDirectories: true)
        let base = "\(stamp)-\(providerName)-\(model.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_"))"
        let encoder = JSONEncoder()
        let answers = try attempts.map { String(decoding: try encoder.encode($0), as: UTF8.self) }.joined(separator: "\n") + "\n"
        try answers.write(to: resultsFolder.appendingPathComponent(base + ".jsonl"), atomically: true, encoding: .utf8)
        let markdown = "# Pointing eval · \(setup)\n\n\(cases.count) cases, \(ISO8601DateFormatter().string(from: Date()))\n\n\(table)\n"
        let out = options["out"].map { URL(fileURLWithPath: $0) } ?? resultsFolder.appendingPathComponent(base + ".md")
        try markdown.write(to: out, atomically: true, encoding: .utf8)
        print("\nSaved \(out.path) (answers: \(base).jsonl)")
    }

    private static func runOne(_ evalCase: PointingEvalCase, mode: PointingEvalMode, model: String, provider: VisionChatProvider,
                               convention: CoordinateConvention, casesFolder: URL) async throws -> Attempt {
        var imageData = try Data(contentsOf: casesFolder.appendingPathComponent(evalCase.image))
        var imageLabel = "screen 1 of 1 — cursor is on this screen (primary focus) (image dimensions: \(evalCase.screenshotWidth)x\(evalCase.screenshotHeight) pixels)"
        var userText = evalCase.question
        var markedScreen: Int?
        if mode == .marks {
            let marks = evalCase.setOfMarks
            if !marks.marks.isEmpty, let marked = MarkRenderer.draw(marks, on: imageData) {
                imageData = marked
                imageLabel += " (with numbered marks)"
                userText += "\n\nmarks on screen 1:\n" + marks.textList
                markedScreen = 1
            }
        }
        let request = VisionChatRequest(
            model: model,
            systemPrompt: try PromptBuilder.voiceSystemPrompt(screenCount: 1, markedScreen: markedScreen),
            history: [],
            images: [LabeledImage(data: imageData, label: imageLabel)],
            userText: userText)
        let start = Date()
        let answer: String
        do {
            answer = try await provider.streamReply(request, onTextChunk: { _ in })
        } catch {
            print("   ⚠️ \(error)")
            answer = ""
        }
        let seconds = Date().timeIntervalSince(start)
        let point = PointingEvalScorer.landingPoint(answer: answer, mode: mode, evalCase: evalCase, convention: convention)
        let hit = point.map { PointingEvalScorer.isHit(x: $0.x, y: $0.y, target: evalCase.target) } ?? false
        return Attempt(caseID: evalCase.id, mode: mode.rawValue, answer: answer, x: point?.x, y: point?.y, hit: hit, seconds: seconds)
    }

    /// ANTHROPIC_API_KEY, or the key Pip saved in the Keychain. macOS asks the
    /// user to allow this tool to read it; the key is never printed.
    private static func anthropicKey() throws -> String {
        if let key = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"], !key.isEmpty { return key }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "io.github.hoatinh-le.pip.apikey",
            kSecAttrAccount as String: "anthropic",
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, let key = String(data: data, encoding: .utf8), !key.isEmpty else {
            throw EvalError("no Anthropic key: set ANTHROPIC_API_KEY or save one in Pip first")
        }
        return key
    }
}
