import AppKit
import Darwin

func launchViewer(_ files: [String]) throws {
    var size: UInt32 = 0
    _ = _NSGetExecutablePath(nil, &size)
    var path = [CChar](repeating: 0, count: Int(size))
    guard _NSGetExecutablePath(&path, &size) == 0 else {
        throw ViewError("Could not locate the docpeek executable.")
    }
    let executable = URL(fileURLWithPath: String(cString: path)).resolvingSymlinksInPath()
    let app = executable.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    guard app.pathExtension == "app" else { throw ViewError("Run docpeek from its installed app bundle.") }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    process.arguments = ["-a", app.path] + files
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw ViewError("Could not open docpeek.app.") }
}

let arguments = Array(CommandLine.arguments.dropFirst()).filter { !$0.hasPrefix("-psn_") }
switch arguments.first {
case "--mcp": MCP.serve()
case "--version": print("docpeek 0.2.0")
case "--help", "-h":
    print("""
    Usage: docpeek FILE.md […] | docpeek FILE.pdf [--page N]
           docpeek FILE.pdf --source FILE.tex --line N [--column N] [--synctex-dir DIR]
           docpeek --mcp
    """)
case nil:
    let app = NSApplication.shared
    let viewer = Viewer()
    app.setActivationPolicy(.regular)
    app.delegate = viewer
    app.run()
default:
    do {
        if URL(fileURLWithPath: arguments[0]).pathExtension.lowercased() == "pdf" {
            if arguments.count > 1, arguments.dropFirst().allSatisfy({ URL(fileURLWithPath: $0).pathExtension.lowercased() == "pdf" && !$0.hasPrefix("--") }) {
                for file in arguments { try PDFRequest([file]).open() }
            } else {
                try PDFRequest(arguments).open()
            }
            exit(0)
        }
        let files = arguments.map { URL(fileURLWithPath: $0).standardizedFileURL.path }
        try launchViewer(files)
    } catch {
        fputs("docpeek: \(error.localizedDescription)\n", stderr)
        exit(1)
    }
}
