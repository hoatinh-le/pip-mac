# Pip

**An open-source, bring-your-own-key AI buddy that lives next to your cursor on your Mac.** Hold a shortcut, ask out loud, and Pip looks at your screen, answers with its voice, and points at the thing you need.

> ⚠️ **Early, unsigned builds.** Pip is in early development (milestone M0). Builds on the Releases page are not signed by Apple, so macOS will block them the first time you open them. See [docs/faq.md](docs/faq.md). Building from source avoids this.

## What makes Pip different

- **BYOK (bring your own key):** you use your own Anthropic API key (or local models later). The key is stored in your Mac's Keychain and is sent only to the provider you choose. There is no Pip server in the middle.
- **No telemetry:** Pip sends no analytics, no crash reports and no usage data anywhere. `scripts/check-no-telemetry.sh` runs on every pull request to keep it that way.
- **Open source (MIT):** read every line of the code you run.

> **Pip ≠ Python's pip.** This app has nothing to do with the Python package installer. Never run `pip install` to get it. When Pip reaches Homebrew it will be the cask `pip-mac`.

## Build it yourself

Requires macOS 14.2 or later and a recent Xcode.

```bash
git clone https://github.com/hoatinh-le/pip-mac && cd pip-mac
open Pip.xcodeproj          # scheme "Pip" → Run
```

Locally built apps are not quarantined, so Gatekeeper does not block them. Pip lives in the menu bar (no Dock icon) and asks for Microphone, Accessibility and Screen Recording permissions.

## Status

Pip is being built in public, milestone by milestone. See the [Pip roadmap board](https://github.com/users/hoatinh-le/projects) and the [milestones](https://github.com/hoatinh-le/pip-mac/milestones).

## Credits

Based on [farzaa/clicky](https://github.com/farzaa/clicky) (MIT) by Farza Majeed. Thank you for open-sourcing it! The original copyright notice is kept in [LICENSE](LICENSE), and this repository keeps the upstream git history.

Pip is **not affiliated with HeyClicky / Humansongs Inc.** If you want the official commercial app, see [heyclicky.com](https://www.heyclicky.com/).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md), [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md), [SECURITY.md](SECURITY.md) and [PRIVACY.md](PRIVACY.md).

## License

[MIT](LICENSE)
