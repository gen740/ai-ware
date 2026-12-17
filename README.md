# ai-ware

Small native tools for working with AI agents. C++ and Swift are the default implementation languages. Tools are independent: no shared runtime, added service, or package dependency unless a tool needs it.

## Docpeek

A native macOS Markdown and live PDF viewer with SyncTeX and a local stdio MCP server. It uses AppKit, WebKit and PDFKit, with cmark-gfm for Markdown. The Nix package includes SyncTeX, not a TeX distribution.

```sh
nix run github:gen740/ai-ware#docpeek -- report.md
nix run github:gen740/ai-ware#docpeek -- --mcp
```

See [Docpeek](docpeek/README.md) for macOS requirements, PDF navigation and MCP tools. It is the first tool, under `docpeek/`. The [original repository](https://github.com/gen740/docpeek) is retained as a read-only archive for existing installations.

The public remote is for `main` only. Keep work in progress local or on a separate, private remote; branch names do not make content private on GitHub.
