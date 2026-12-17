// Run on macOS without XCTest or a package dependency:
//   xcrun swiftc Sources/mdview/{IPC,PDFPreview}.swift scripts/smoke-pdf.swift -o /tmp/mdview-smoke
//   /tmp/mdview-smoke
import AppKit
import PDFKit

func launchViewer(_ files: [String]) throws {
    throw ViewError("The smoke test does not use Launch Services.")
}

@main
enum PDFSmoke {
    static func main() throws {
        _ = NSApplication.shared
        let output = """
        This is SyncTeX command line utility, version 1.5
        SyncTeX result begin
        Output:example.pdf
        Page:2
        x:45.25
        y:120.5
        h:40
        v:121
        SyncTeX result end
        """
        let location = try PDFLocation.syncResult(output)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let path = directory.appendingPathComponent("test.pdf")
        try pdf(pages: 2).write(to: path, options: .atomic)
        let viewer = try PDFPreview(url: path)
        defer { viewer.close() }
        guard let document = viewer.pdfView.document, document.pageCount == 2 else {
            throw ViewError("Could not open the 2-page test PDF.")
        }
        let destination = try location.destination(in: document)
        guard let page = destination.page, document.index(for: page) == 1,
              abs(destination.point.x - 45.25) < 0.01, abs(destination.point.y - 679.5) < 0.01,
              (try? PDFLocation.syncResult("No tag for source")) == nil,
              (try? PDFLocation(page: 3, point: nil).destination(in: document)) == nil
        else { throw ViewError("SyncTeX page or point was wrong.") }
        viewer.pdfView.autoScales = false
        viewer.pdfView.scaleFactor = 1.4
        try Data("%PDF-1.7\nincomplete".utf8).write(to: path, options: .atomic)
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        guard viewer.pdfView.document === document else { throw ViewError("An incomplete PDF replaced the previous one.") }
        try pdf(pages: 3).write(to: path, options: .atomic)
        let deadline = Date().addingTimeInterval(3)
        while viewer.pdfView.document?.pageCount != 3, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        guard viewer.pdfView.document?.pageCount == 3,
              abs(viewer.pdfView.scaleFactor - 1.4) < 0.01
        else { throw ViewError("Live replacement was missed or zoom was reset.") }
        print("PDF: invalid update rejected, atomic live replacement detected, zoom retained, SyncTeX page/point correct.")
    }

    private static func pdf(pages: Int) throws -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 600, height: 800)
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil)
        else { throw ViewError("Could not create the PDF fixture.") }
        for _ in 0..<pages {
            context.beginPDFPage(nil)
            context.fill(CGRect(x: 20, y: 20, width: 20, height: 20))
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }
}
