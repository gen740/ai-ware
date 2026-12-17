# docpeek

A small, read-only macOS viewer for local Markdown and PDF files. Run `docpeek report.md`; the open window follows saves from your editor or AI agent. It uses AppKit, WebKit, and GitHub's cmark-gfm parser, not an Electron runtime.

## Run with Nix

On macOS 14 or later with flakes enabled:

```sh
nix run github:gen740/ai-ware#docpeek -- report.md
nix run github:gen740/ai-ware#docpeek -- --mcp
```

The first source build can download the Swift toolchain and macOS SDK. They are not needed by the running app.

For a Codex MCP entry that runs through Nix:

```sh
codex mcp add docpeek -- nix run github:gen740/ai-ware#docpeek -- --mcp
```

## Live PDF preview and forward SyncTeX

From this checkout, run without installing an app or changing your Nix profile:

    nix run /path/to/docpeek -- report.pdf
    nix run /path/to/docpeek -- report.pdf --page 3
    nix run /path/to/docpeek -- report.pdf --source src/main.tex --line 233
    nix run /path/to/docpeek -- notes.md

PDFKit keeps an open window updated when the PDF is overwritten or atomically
replaced. It keeps the last valid rendering during an incomplete build and
restores the reading position and zoom on successful reload. Run the command
again with the same path to jump within the existing window.

For source-to-PDF navigation, compile with -synctex=1 and keep the resulting
.synctex.gz beside the matching PDF (or specify --synctex-dir DIR). Paths are
relative to the caller's directory; --column N defaults to 1. This is forward
SyncTeX only; docpeek does not call back into an editor. The Nix package
includes the SyncTeX binary, not a LaTeX distribution. It does not change the
default PDF viewer, write notes, or save window state.

The Markdown MCP tools are unchanged. The separate preview_pdf MCP tool
opens or focuses a PDF by absolute path and accepts an optional 1-based
page number. SyncTeX source-line jumps are available from the CLI. PDF
windows are not included in the Markdown document list.

## Install from source

macOS 13+ and Swift 5.9+ (Xcode Command Line Tools):

```sh
git clone https://github.com/gen740/ai-ware.git
cd ai-ware/docpeek
./scripts/install.sh
docpeek report.md
```

The installer puts the app in `~/Applications` and links the executable in `~/.local/bin`. Add the latter to your PATH if needed. Check with `swift test`.

## MCP

Configure your MCP client to run `~/.local/bin/docpeek --mcp` over stdio. For Codex, for example:

```sh
codex mcp add docpeek -- "$HOME/.local/bin/mdview" --mcp
```

| Tool | Arguments | Effect |
| --- | --- | --- |
| `list_documents` | none | List open windows with their IDs, paths, and line counts. |
| `open_document` | `path` | Open or focus an absolute local Markdown path. Returns its ID. |
| `close_document` | `document` | Close by ID. Does not modify the file. |
| `highlight_line` | `document`, `line` | Highlight the rendered block containing the source line, or the nearest block for blank lines. Lines are 1-based. |
| `list_comment` | `document` | Read comments entered in the viewer, with source line and `stale` if that line changed. |
| `preview_pdf` | `path`, optional `page` | Open or focus a live PDF preview, optionally at a 1-based page. |

Select text and choose **Add comment** beside the selection. The comment stays in a bubble beside that text while the window is open. There is no viewer toolbar or Markdown editor. Close the window to discard its comments and highlight. Nothing is written to the Markdown file. There are no app preferences, document history, or saved annotations. The local MCP bridge uses a private temporary Unix socket and serves no HTTP. Configure it only in clients you trust to open local Markdown and read the comments you add.

Supports CommonMark, tables, task lists, strikethrough, and autolinks with light and dark GitHub-style themes. Raw HTML and automatic fetching of linked images are disabled. GitHub-specific services such as issue expansion, math and Mermaid rendering are outside this initial version.
