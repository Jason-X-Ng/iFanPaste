# Contributing to iFanPaste

Thank you for your interest in contributing to **iFanPaste**!

## Development Workflow

1. Fork the repository and create a feature branch from `main`.
2. Make sure you have macOS 14+ and Swift 6+ (Xcode Command Line Tools).
3. Run tests locally before opening a pull request:
   ```bash
   swift test
   ./scripts/build-app.sh
   ```
4. Keep UI additions faithful to the **Mac OS X Aqua** design system (`Sources/iFanPaste/Design/AquaDesignSystem.swift`) and verify both **Light** and **Dark** themes across gel tints.
5. Never store plaintext clipboard data on disk or upload unencrypted payloads to iCloud.

## Pull Requests

- Describe the motivation and visual/behavioral changes clearly.
- Include unit tests in `Tests/iFanPasteTests/` for core storage, encryption, classification, or sync changes.
