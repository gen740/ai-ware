import AppKit
import PDFKit

struct PDFLocation {
    let page: Int
    let point: CGPoint?

    static func syncResult(_ output: String) throws -> PDFLocation {
        var inside = false
        var page: Int?
        var x: Double?
        var y: Double?
        for line in output.split(whereSeparator: \.isNewline) {
            if line == "SyncTeX result begin" { inside = true; continue }
            if line == "SyncTeX result end" { break }
            guard inside, let separator = line.firstIndex(of: ":") else { continue }
            let value = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            switch line[..<separator] {
            case "Page": page = Int(value); x = nil; y = nil
            case "x": x = Double(value)
            case "y": y = Double(value)
            default: break
            }
            if let page, page > 0, let x, x.isFinite, let y, y.isFinite {
                return PDFLocation(page: page, point: CGPoint(x: x, y: y))
            }
        }
        throw ViewError("SyncTeX found no position for that source line. Check the PDF, source path and matching .synctex.gz.")
    }

    static func forward(pdf: URL, source: URL, line: Int, column: Int, directory: String?) throws -> PDFLocation {
        let paths = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":")
        guard let executable = paths.map({ URL(fileURLWithPath: String($0)).appendingPathComponent("synctex") })
            .first(where: { FileManager.default.isExecutableFile(atPath: $0.path) })
        else { throw ViewError("SyncTeX not found. Use the Nix package or put synctex on PATH.") }
        let output = Pipe()
        let process = Process()
        process.executableURL = executable
        var arguments = ["view", "-i", "\(line):\(column):\(source.path)", "-o", pdf.path]
        if let directory { arguments += ["-d", directory] }
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return try syncResult(String(decoding: data, as: UTF8.self))
    }

    func destination(in document: PDFDocument) throws -> PDFDestination {
        guard page > 0, page <= document.pageCount, let pdfPage = document.page(at: page - 1)
        else { throw ViewError("Page \(page) is outside the PDF (\(document.pageCount) pages).") }
        let media = pdfPage.bounds(for: .mediaBox)
        let crop = pdfPage.bounds(for: .cropBox)
        // SyncTeX reports points from the top-left of the output page.
        let x = point.map { media.minX + $0.x } ?? crop.minX
        let y = point.map { media.maxY - $0.y } ?? crop.maxY
        return PDFDestination(page: pdfPage, at: CGPoint(
            x: min(crop.maxX, max(crop.minX, x)), y: min(crop.maxY, max(crop.minY, y))))
    }
}

struct PDFRequest {
    let pdf: URL
    let location: PDFLocation?

    init(_ arguments: [String]) throws {
        pdf = URL(fileURLWithPath: arguments[0]).standardizedFileURL
        var page: Int?, line: Int?, column: Int?
        var source: URL?, directory: String?
        var options = Set<String>()
        func integer(_ value: String, _ option: String) throws -> Int {
            guard let n = Int(value), n > 0 else { throw ViewError("\(option) requires a positive integer.") }
            return n
        }
        var index = 1
        while index < arguments.count {
            let key = arguments[index]
            guard index + 1 < arguments.count, options.insert(key).inserted
            else { throw ViewError("Missing value or duplicate option: \(key).") }
            let value = arguments[index + 1]
            switch key {
            case "--page": page = try integer(value, key)
            case "--line": line = try integer(value, key)
            case "--column": column = try integer(value, key)
            case "--source": source = URL(fileURLWithPath: value).standardizedFileURL
            case "--synctex-dir": directory = URL(fileURLWithPath: value).standardizedFileURL.path
            default: throw ViewError("Unknown PDF option: \(key). See docpeek --help.")
            }
            index += 2
        }
        if source != nil || line != nil || column != nil || directory != nil {
            guard let source, let line, page == nil
            else { throw ViewError("Use --source FILE.tex --line N together, without --page.") }
            guard FileManager.default.fileExists(atPath: pdf.path)
            else { throw ViewError("Build the PDF before using SyncTeX.") }
            location = try PDFLocation.forward(pdf: pdf, source: source, line: line, column: column ?? 1, directory: directory)
        } else {
            location = page.map { PDFLocation(page: $0, point: nil) }
        }
    }

    func open() throws {
        var args: Object = ["path": pdf.path]
        if let location {
            args["page"] = location.page
            if let point = location.point {
                args["x"] = Double(point.x)
                args["y"] = Double(point.y)
            }
        }
        _ = try IPC.call("preview_pdf", args)
    }
}

final class PDFPreview: NSWindowController, NSWindowDelegate {
    let url: URL
    let pdfView = PDFView(frame: .zero)
    var onClose: (() -> Void)?
    private var lastKey: String?
    private var timer: Timer?

    init(url: URL) throws {
        self.url = url
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 740),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = url.lastPathComponent
        window.delegate = self
        window.isRestorable = false
        window.isReleasedWhenClosed = false
        window.center()
        pdfView.displayMode = .singlePageContinuous
        pdfView.autoScales = true
        window.contentView = pdfView
        try reload()
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            try? self?.reload()
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    deinit { timer?.invalidate() }

    private func fileKey() throws -> String {
        let a = try FileManager.default.attributesOfItem(atPath: url.resolvingSymlinksInPath().path)
        return "\(a[.systemFileNumber] ?? 0):\(a[.size] ?? 0):\((a[.modificationDate] as? Date)?.timeIntervalSinceReferenceDate ?? 0)"
    }

    func reload() throws {
        let key = try fileKey()
        guard key != lastKey else { return }
        // Take a snapshot so that a failed/incomplete build cannot mutate the
        // PDFDocument currently being shown.
        let data = try Data(contentsOf: url)
        guard key == (try fileKey()), let document = PDFDocument(data: data),
              !document.isLocked, document.pageCount > 0
        else { throw ViewError("Could not read a complete, unlocked PDF: \(url.lastPathComponent).") }

        let current = pdfView.currentDestination
        let previousIndex = current.flatMap { $0.page }.flatMap { pdfView.document?.index(for: $0) }
        let zoom = pdfView.scaleFactor
        let fit = pdfView.autoScales
        pdfView.document = document
        pdfView.autoScales = fit
        if !fit { pdfView.scaleFactor = zoom }
        if let previousIndex, let current, previousIndex != NSNotFound,
           let page = document.page(at: min(previousIndex, document.pageCount - 1)) {
            pdfView.go(to: PDFDestination(page: page, at: current.point))
        }
        lastKey = key
    }

    func focus(_ location: PDFLocation?) throws {
        let destination = try location.map { location in
            guard let doc = pdfView.document else { throw ViewError("PDF is not available.") }
            return try location.destination(in: doc)
        }
        showWindow(nil)
        // Scroll after the NSWindow has laid out the PDF scroll view.
        if let destination { pdfView.go(to: destination) }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        onClose?()
    }
}
