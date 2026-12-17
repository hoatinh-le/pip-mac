# PipCore

Pure Swift logic for Pip, with no AppKit/SwiftUI so it builds and tests on Linux too.

```bash
swift test --package-path Packages/PipCore
```

Mac-only code (windows, audio, screen capture, Keychain) stays in `App/`.
