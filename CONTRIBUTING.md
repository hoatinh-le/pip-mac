# Contributing to Pip

Thanks for helping! Pip is a small, friendly project.

## Ground rules

- **One change = one branch = one pull request** into `main`. CI must be green before merge.
- **Sign off your commits (DCO):** use `git commit -s`. This adds a `Signed-off-by:` line saying you wrote the change and have the right to contribute it under the MIT licence ([developercertificate.org](https://developercertificate.org)).
- **Conventional Commits** for commit messages and PR titles: `feat: …`, `fix: …`, `docs: …`, `chore: …`, `ci: …`, `refactor: …`, `test: …`.
- **No telemetry, ever.** Do not add analytics, crash reporters or any network call that is not the user's chosen AI provider. `scripts/check-no-telemetry.sh` checks this.
- **Never commit secrets.** API keys live in the user's Keychain only. Personal signing settings go in the git-ignored `Local.xcconfig`.
- Only take MIT, BSD or Apache-2.0 dependencies. Never paste GPL code.
- UI changes: include a screenshot or GIF and a short "How to check" list in the PR.

## Building

```bash
open Pip.xcodeproj   # scheme "Pip"
```

or from the command line:

```bash
xcodebuild -project Pip.xcodeproj -scheme Pip -configuration Debug CODE_SIGN_IDENTITY=- build
```
