# Pip FAQ

## Installing a build from the Releases page (macOS 26 / 15)

Pip is not signed by Apple yet (that needs a paid Apple Developer account; planned for release 0.1). macOS therefore blocks the downloaded app the first time. This is expected.

1. Open the [Releases page](https://github.com/hoatinh-le/pip-mac/releases) and download `Pip-vX.Y.Z-macos-unsigned.zip` (Safari unzips it automatically; otherwise double-click the zip).
2. Drag **Pip** into **Applications**.
3. Double-click **Pip**. macOS says *"Pip" Not Opened* / *Apple could not verify…*. Click **Done** (not "Move to Bin").
4. Open **System Settings › Privacy & Security**, scroll down to **Security**. Next to *"Pip" was blocked to protect your Mac*, click **Open Anyway**, then enter your Mac password (or Touch ID).
5. Confirm **Open Anyway** once more. Pip appears in the menu bar (a small triangle, no Dock icon).

You only do this once per downloaded version.

**macOS 14 Sonoma:** Control-click (right-click) **Pip** in Applications › **Open** › **Open**.

**"Pip is damaged and can't be opened":** this usually means quarantine plus no Apple signature, not real damage. In Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Pip.app
```

**Why?** Apple can only vouch for an app after the developer pays for a Developer ID and Apple notarises the app. Until then, Gatekeeper asks *you* to decide. You can check that the zip really came from this repository's CI:

```bash
shasum -a 256 -c Pip-vX.Y.Z-macos-unsigned.zip.sha256
gh attestation verify Pip-vX.Y.Z-macos-unsigned.zip --repo hoatinh-le/pip-mac
```

## Permissions

Pip needs **Microphone** (to hear you), **Accessibility** (for the global Control+Option shortcut) and **Screen Recording** (to see your screen when you ask). Grant them in **System Settings › Privacy & Security**.

**Stale entries after a rebuild or update.** If Pip asks for Accessibility (or Screen Recording) again although it already looks switched on, or ⌃⌥ does nothing:

1. Quit Pip (menu-bar triangle › **⏻ Quit Pip**).
2. Open **System Settings › Privacy & Security › Accessibility**. There may be one or more **Pip** entries. Select each one and click **–** (minus) to remove it. Do the same under **Screen Recording** if needed.
3. Start Pip again and grant the permission when it asks (or switch it on in the list).

This happens because macOS remembers permissions by the app's code signature; an older build with a different signature leaves an entry that looks on but no longer matches.

**Permissions look on but don't work** (shortcut does nothing, screenshots fail): macOS remembers permissions by the app's code signature, and a new build can look like a different app. Fix: in **System Settings › Privacy & Security › Screen Recording** (and **Accessibility**) select Pip, remove it with **−**, then add/grant it again. Terminal alternative:

```bash
tccutil reset ScreenCapture io.github.hoatinh-le.pip
tccutil reset Accessibility io.github.hoatinh-le.pip
```

Releases are all signed with the same project certificate ("Pip CI Signing"), so updating from one release to the next should keep permissions. (To be confirmed in M1.8.)

## Kokoro, the on-device voice

**What is it?** Kokoro is a small, natural-sounding voice model (Kokoro-82M, Apache-2.0) that runs on your Mac with Apple's Core ML, through the FluidAudio library. It is free, needs no key, and works offline once downloaded. Nothing about your answers is sent anywhere to speak them.

**How do I get it?** Settings › Voice › **Download (≈145 MB)**. It downloads once (about a minute on a normal connection), then gets ready (the first time takes up to half a minute while macOS prepares the model). Pip then uses Kokoro by default, unless you picked another engine yourself.

**Where does it live, and how do I remove it?** In `~/Library/Application Support/Pip/Models`. Settings › Voice › **Remove** deletes that folder and Pip goes back to the macOS system voice. Deleting the folder by hand does the same.

**It doesn't speak / it sounds wrong.** Pip falls back to the system voice whenever Kokoro fails, so you always hear an answer. Try **Remove**, then **Download** again.

## Building from source

Building on your own Mac avoids Gatekeeper entirely (locally built apps are not quarantined). See the README. To keep permissions across rebuilds, run `scripts/setup-local-signing.sh` once.

## Is this Python's pip?

No. **Pip ≠ Python's pip.** Never run `pip install` to get this app.
