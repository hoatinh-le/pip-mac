# Pip UI design spec: the HeyClicky look, Pip's own mark

*Version 1 · 18 Dec 2026 · author: ui-ux-designer session · for builders of `hoatinh-le/pip-mac`*

**What this is.** The visual spec for every MVP (U1–U30) and v1 (V1–V20) surface in `plan/build-steps.md` §4. Pip should **look like today's HeyClicky**: black notch island with Listening / Thinking / Speaking strips, a black panel that drops out of the notch with Home / Agents / Settings tabs, dark cards with white pill buttons, a coloured triangle buddy next to the pointer. (User decision, 18 Dec: today's HeyClicky, **not** the original open-source menu-bar panel.) We copy the **visual language** (layout, sizes, colours, motion, type, tone of copy). We do **not** copy HeyClicky's logo, cloud/"Puff Pals" mascots, the name, or marketing art. Pip gets its own mark (§1.9).

**Evidence tags used on every value:**
- **[SRC]**: exact, read from the MIT source in `clicky/leanring-buddy/` (`DesignSystem.swift`, `OverlayWindow.swift`, `CompanionPanelView.swift`, `CompanionResponseOverlay.swift`).
- **[PLAN]**: already decided in `build-steps.md`.
- **[SHOT]**: measured or colour-sampled from a screenshot in `screenshots/` (pixel-measured where it says "measured").
- **[EST]**: my estimate from screenshots whose pixel-to-point scale is unknown (video frames, press photos). Treat as a starting value; tune on the Mac.

Screenshot names below are files in `/root/work/hey-clicky/screenshots/`.

**How the screenshots were read.** The MiniMax `understand_image` tool (via public temp uploads), plus direct pixel measurement with PIL on the worker for the notch-island GIF (frame timing, island sizes, state colours). Vision-model sizes are rough, so most sizes from video frames are marked [EST].

---

## 0. Ground rules (read first)

1. **Black is hardware.** Anything that touches the notch is pure `#000000`, opaque, so it merges with the camera housing. Never use a translucent material on the notch shape.
2. **One accent = the buddy colour.** HeyClicky tints selected states (selected speed pill, selected colour tile) with the cursor colour the user picked (red in the May 13 and v1.0.45 shots). Pip does the same: `accent = buddyColor` (default blue `#3380FF`). [SHOT `04-notch-panel-home-tab-cursor-color-dock-clicky-may13.png`, `12-settings-voice-speech-speed-v1.0.45.png`]
3. **Primary actions are white pills on black.** "See what's new", "Unmute", "Expand Home", "Continue" are all off-white capsules with near-black text. Blue filled buttons are the *old* OSS look; use them only for "Grant" in the permission rows. [SHOT `04-notch-card-whats-new-v1.0.47.png`, `04-notch-card-mac-muted-clipboard-v1.0.48.png`, `04-notch-quick-peek-clickys-list-v1.0.52.png`]
4. **Copy voice.** Short, lowercase in Pip's own speech (bubbles, the island, onboarding lines), sentence case in UI chrome (buttons, settings labels). Friendly, a little cheeky, never cute-for-its-own-sake. Kaomoji at most once per screen and only in Pip's speech (`^_^`). Pip says "i", never "we".
5. **Never steal focus.** Every panel is a non-activating `NSPanel` except when it needs typing (composer, key field), and focus returns to the previous app afterwards.
6. **Dark only** for Pip's own surfaces (notch, pill, cards, bubbles, onboarding). The v1 pop-out Home window (V3) follows system light/dark, like HeyClicky's.

---

## 1. Design tokens

Put all of this in `App/DesignSystem.swift` (namespace `DS`, which exists upstream). Swift names are given so builders don't invent new ones.

### 1.1 Colours

**Surfaces (dark)**

| Token | Hex | Use | Tag |
|---|---|---|---|
| `DS.Colors.notch` | `#000000` | notch island, notch panel, pill fallback (pill at 92 % opacity) | [SHOT island GIF, measured] [PLAN pill] |
| `DS.Colors.background` | `#101211` | onboarding window, settings window, legacy panel | [SRC] |
| `DS.Colors.card` | `#151515` | floating cards (muted card, missing-key card, agent cards), bubbles' dark variant | [SHOT `04-notch-card-mac-muted-clipboard-v1.0.48.png`] [EST] |
| `DS.Colors.surface1` | `#171918` | rows and inset cards inside the panel | [SRC] |
| `DS.Colors.surface2` | `#202221` | text fields, keycap chips, segmented control track | [SRC] |
| `DS.Colors.surface3` | `#272A29` | hover | [SRC] |
| `DS.Colors.surface4` | `#2E3130` | pressed | [SRC] |
| `DS.Colors.closeButton` | `#2A2A2C` fill, `#3A3A3A` 1 pt stroke | the round ✕ on cards | [SHOT whats-new, muted] [EST] |
| `DS.Colors.borderSubtle` | `#373B39` | dividers, card outlines (use at 60 %) | [SRC] |
| `DS.Colors.borderStrong` | `#444947` | focused field | [SRC] |

**Text**

| Token | Hex | Tag |
|---|---|---|
| `textPrimary` | `#ECEEED` (on pure black use `#F5F5F7`) | [SRC] / [SHOT whats-new] |
| `textSecondary` | `#ADB5B2` (HeyClicky uses a cooler `#9FA0A5`; keep upstream) | [SRC] / [SHOT voice-speed] |
| `textTertiary` | `#6B736F` | [SRC] |
| `textOnLight` | `#111111` | text on white pills [SHOT muted] |

**Buddy colours (cursor swatches)** — the default is upstream's blue. The 4 HeyClicky-style swatches come first, then 2 extras from upstream's palette, for the 6 in M5.3.

| Name | Hex | Tag |
|---|---|---|
| Blue (default) | `#3380FF` | [SRC `overlayCursorBlue`] |
| Red | `#FF4045` | [SHOT `02-menubar-panel-v1.0.4-cursor-color-picker-lifehacker.jpg`] [EST] |
| Yellow | `#FFD91A` | [SHOT same] [EST] |
| Green | `#00DF8A` | [SHOT same] [EST] |
| Purple | `#8F46EB` | [SRC `floatingGradientPurple`] |
| Orange | `#FF8C33` | [SRC `floatingGradientOrange`] |
| Custom | `ColorPicker`, saturation clamped ≥ 0.5 and brightness ≥ 0.7 so the glow still reads on dark and light apps | new |

`buddyColor` drives: the triangle, its glow, the pointer bubble, the selected-state accent (§0.2), the tiny triangle in the pill and the hover wing.

**Notch state colours** — fixed, not the buddy colour (that is how HeyClicky does it; see question D2 in §5).

| State | Indicator + glow | Tag |
|---|---|---|
| Listening | cyan `#5FE8F5` (glow `#58CCDC`) | [SHOT `04-notch-camera-island-listening-thinking-speaking-v1.1.5.gif`, pixel-sampled frame 30] |
| Thinking | magenta `#EC7CD8` (glow `#B058A4`) | [SHOT same, frame 84] |
| Speaking | orange `#FCA858` (glow `#C48048`) | [SHOT same, frame 120] |

**Semantic**

| Token | Hex | Use | Tag |
|---|---|---|---|
| `success` | `#34D399` | "Granted", key works, Done pill text, idle status dot | [SRC] |
| `successPillFill` | `#174C37` | Done pill | [SHOT `06-agents-result-card-organize-desktop-done-apr23.png`] [EST] |
| `warning` | `#FFB224` | missing permission icons, cost ring 80 %, Running pill | [SRC] |
| `warningText` | `#F1A10D` | | [SRC] |
| `destructive` | `#E5484D` | error bubble, cost ring 100 %, Remove key | [SRC] [PLAN M1.5] |
| `destructiveText` | `#FF6369` | | [SRC] |
| `info` | `#70B8FF` | links | [SRC] |
| `statusActive` | `#60A5FA` | header dot while listening/thinking/speaking | [SRC blue400] |
| `pillWhite` | `#F5F5F7` (hover `#FFFFFF`, pressed `#E5E5EA`) | primary pill buttons | [SHOT whats-new, muted, quick peek] |

### 1.2 Typography (SF Pro, system font)

All sizes in points. Use `.system(size:weight:)`; never a custom font. Use `.monospacedDigit()` on costs, times, versions and latency numbers.

| Style | Size / weight | Use | Tag |
|---|---|---|---|
| `micro` | 10 semibold, **rounded**, tracking +0.6, UPPERCASE | section labels ("PERMISSIONS", "TODAY") | [SRC] |
| `caption` | 11 regular | subtitles in rows, timestamps, footers | [SRC] / [SHOT quick peek 11] |
| `bubble` | 11 medium | pointer bubble, welcome bubble | [SRC] |
| `footnote` | 12 medium | hints ("Hold ⌃⌥ to talk"), chip labels | [SRC] |
| `body` | 13 regular | reply text, card body, settings rows | [SRC reply 13] |
| `bodyEmph` | 13 semibold | row titles, island labels, pill buttons | [SHOT quick peek titles 13 semibold, whats-new button 13 semibold] |
| `headline` | 14 semibold | panel header "Pip", card title | [SRC] |
| `cardTitle` | 15 bold | 2nd line of notch cards ("You're on v0.1") | [SHOT whats-new] [EST] |
| `pageTitle` | 20 bold | Settings page title ("Voice"), onboarding step heading | [SHOT voice-speed, curious-about-you] [EST] |
| `display` | 28 bold | onboarding welcome only | [EST] |
| `keycap` | 12 medium, SF Mono for the glyph (⌃ ⌥ ⇧ ⌘) + SF Pro for the word | keycap chips | [SHOT 02 v1.0.4] [EST] |

Line height: default. Text in bubbles and cards wraps at the container width; panel rows truncate with a tail ellipsis on one line.

### 1.3 Spacing (4-pt grid) [SRC]

`xs 4 · sm 8 · md 12 · lg 16 · xl 20 · xxl 24 · xxxl 32`

Standard insets: panel content 16 horizontal [SRC]; header 16 × 14 [SRC]; card padding 16 [EST]; row height 44 (setting row), 56 (list row with avatar, like quick peek) [SHOT measured on 1440×932 capture]; gap between cards 8.

### 1.4 Corner radii

| Token | Value | Use | Tag |
|---|---|---|---|
| `bubble` | 6 continuous | pointer bubble, keycap chips (small) | [SRC] |
| `small` | 8 | text fields, segmented items, thumbnails | [SRC] |
| `large` | 10 | onboarding video, buttons in legacy panel, notch bottom corners when collapsed | [SRC] [PLAN] |
| `panel` | 12 | settings pages, reply bubble (13 upstream: 10) | [SRC] |
| `card` | 16 | floating cards, colour tiles, quick peek bottom corners | [SHOT muted 14–16, quick peek 12] [EST] |
| `sheet` | 20 | onboarding window, notch panel bottom corners, agent cards | [SHOT 18–22] [EST] |
| `pill` | height / 2 | all pill buttons, island ends, status pills, composer | [SHOT] |
| `notchEar` | 6 | concave outward fillets where the notch shape meets the top edge of the screen (makes the grown island look like it flows out of the bezel) | [EST, standard notch-app technique] |

Always `style: .continuous`.

### 1.5 Shadows and glow

| Name | Value | Tag |
|---|---|---|
| Buddy glow | `buddyColor`, radius 8, x 0 y 0; radius grows to `8 + (scale − 1) × 20` during flight | [SRC] |
| Speaking glow pulse | buddy glow 8 → 12 → 8, 1.2 s loop, ease-in-out | [PLAN M2.5] |
| Bubble glow | `buddyColor` 50 %, radius 6; on pop-in flares to 100 % radius 10, settles in 0.4 s | [SRC] |
| Card | black 35 %, radius 16, y 8 | [SRC reply overlay] |
| Panel (two layers) | black 30 % r 2 y 1 **+** black 40 % r 24 y 12 | [SRC "two drop shadows", values EST] |
| Onboarding window | black 50 % r 40 y 20 | [EST] |
| Island state glow | radial gradient of the state colour at 35 % → 0, radius 28, centred on the indicator, clipped to the island | [SHOT island GIF] [EST] |
| Selected colour tile | 2 pt `buddyColor` stroke + inner radial glow `buddyColor` 25 % | [SHOT 02 v1.0.4, 04 May 13] [EST] |
| Notch shapes | **no** shadow (they must look like hardware) | [SHOT island GIF] |

### 1.6 Materials

- Notch, island, notch panel: opaque `#000000`. No blur.
- Pill fallback (no notch): black 92 % + `NSVisualEffectView(.hudWindow)` behind at 100 % so text stays legible on light wallpapers [PLAN 92 %; blur is EST].
- Floating cards and bubbles: opaque `#151515` with a 1 pt `white 8 %` inner stroke. No blur (HeyClicky cards read as solid). [SHOT muted]
- Captions bar (V5): black 70 % + `.hudWindow` blur [PLAN].
- Onboarding window and Settings window: `#101211`, opaque, standard window shadow, titlebar hidden (`.fullSizeContentView`, transparent titlebar, traffic lights kept on Settings only).

### 1.7 Motion

| Name | Curve / duration | Use | Tag |
|---|---|---|---|
| `follow` | spring(response 0.2, damping 0.6), mouse polled 60 Hz | buddy follows pointer | [SRC] |
| `firstAppear` | opacity 0 → 1 over 2.0 s ease-out | buddy on launch | [SRC] |
| `flight` | quadratic bezier, control point lifted min(20 % dist, 80 pt); smoothstep easing; duration = dist / 800 clamped 0.6–1.4 s; rotate to travel direction; scale 1 → 1.3 → 1 (peak mid-flight) | pointing | [SRC] |
| `bubblePop` | scale 0.5 → 1, spring(0.4, 0.6); text typed 30–60 ms per char; hold 3.0 s; fade 0.5 s | pointer bubble | [SRC] |
| `waveform` | 36 fps redraw, bar height = 3 + 10 × level × profile + idle sine | buddy listening | [SRC] |
| `spinner` | one turn per 0.8 s, linear, forever | buddy thinking | [SRC] |
| `captureFlash` | scale 1 → 1.15 → 1 and glow ×1.5, total 120 ms | screen captured | [PLAN M2.2] |
| `islandGrow` | spring(response 0.35, damping 0.8); measured HeyClicky grow ≈ 6 frames × 70 ms ≈ 0.42 s | notch idle → state, state → state width change, collapse | [PLAN] [SHOT measured] |
| `islandContent` | label/indicator fade + 4 pt slide from the notch side, 0.18 s ease-out, starts 0.12 s after the grow | notch | [EST] |
| `panelDrop` | the island's black shape grows down into the panel: spring(0.4, 0.85); content fades in after 0.1 s, 0.2 s | notch panel open | [EST] |
| `panelClose` | reverse, spring(0.3, 0.9) | | [EST] |
| `hover` | 0.15 s ease-out (`DS.Animation.fast`); hover fill white 8 % | buttons and rows | [SRC] |
| `peek` | 250 ms hover delay, tuck 300 ms after exit | quick peek (V1) | [PLAN] |
| `cardIn` | slide down 8 pt + fade, spring(0.35, 0.8); out: fade 0.2 s | notch cards | [EST] |
| `reduceMotion` | if Accessibility › Reduce motion: flights become 0.25 s cross-fades, no scale, no glow pulse, islands fade instead of grow | all | new |

### 1.8 Icons

SF Symbols only, `.medium` weight, 12–14 pt in rows. Permission icons: `mic`, `hand.raised`, `rectangle.dashed.badge.record`, `eye`, `waveform` (Speech Recognition) [SRC + PLAN M1.6]. Tabs: `house`, `sparkles` (Agents), `gearshape` [SHOT 04 home tab].

### 1.9 Pip's own mark (not HeyClicky's)

HeyClicky's current logo is a white mark on a bright-blue sky, and its characters are cloud creatures. Pip avoids both. Pip keeps the **upstream MIT triangle** (that is the product's cursor and is in the open-source code), and adds one thing of its own: **a "pip", a small round dot**.

```
   Pip mark (menu-bar / app icon / onboarding)
        ◢◣            a rounded equilateral triangle tilted −35° (the buddy)
       ◢  ◣           with a round "pip" dot (Ø = 22 % of the side) sitting
      ◢ ●  ◣          off-centre towards the tail, cut out of the triangle
     ◢◢◢◢◢◢◣
```

- **Menu-bar icon:** 18 × 18 pt template image, triangle drawn at 70 %, rotated 35° [SRC upstream], plus the cut-out dot. Black template, so macOS tints it.
- **App icon:** macOS squircle, background `#101211` → `#1A1D1C` vertical gradient, the triangle in `#3380FF` with its glow, the dot white. No sky, no clouds, no face.
- **Wordmark:** "pip" in SF Pro Rounded Bold, lowercase. Not "Pip" in a custom font.
- The cursor buddy itself has **no dot** (at 16 pt it would be noise); the dot is for the mark only.

---

## 2. Screen-by-screen spec

Format for each: **ID · ref · wireframe · elements & sizes · states · motion · copy**. Pip's notch geometry is computed, never hard-coded: `notchW`, `notchH` come from `NSScreen.safeAreaInsets.top` and `auxiliaryTopLeftArea/RightArea` (typically ≈ 185–200 × 32–38 pt) [PLAN M4.1].

### 2.1 Cursor buddy (overlay, one transparent click-through window per display) [SRC]

#### U17 · Idle / following
Ref: `01-cursor-buddy-blue-triangle-beside-pointer-xcode-apr7.png`, `01-cursor-buddy-following-pointer-davinci-apr7.png`

```
   ↖ (system pointer)
        +35 pt →
            ◣  ← 16×16 pt triangle, −35°, buddyColor, glow r8
        +25 pt ↓
```
- 16 × 16 pt equilateral triangle, fill `buddyColor`, rotation −35°, glow r 8. Offset **+35 pt right, +25 pt down** from the pointer hotspot [SRC].
- Follows with `follow` spring. Hidden on displays without the pointer. Fades in over 2 s the first time.
- **Hide floating cursor** (Settings › Cursor, M5.3): buddy is hidden while idle; it appears at key-down under the pointer (fade 0.2 s) and leaves after the answer. Turning the setting on shows the bubble "okay, see you <3" for 1.5 s, then fades.

#### U18 · Listening (⌃⌥ held)
Ref: `01-cursor-buddy-oss-demo-triangle-closeup.png`
```
   ↖
          ▁▃█▃▁   ← 5 bars, 2 pt wide, 2 pt gaps, 3–13 pt tall
```
- Replaces the triangle at the same spot: 5 bars, 2 pt wide, profile [0.4, 0.7, 1.0, 0.7, 0.4], base 3 pt + up to 10 pt × mic level + idle sine; `buddyColor` with glow r 6 at 60 % [SRC]. 36 fps.
- Notch island shows **Listening** at the same time (U4).

#### U19 · Capture flash
- At key-down (and at release if held > 10 s): the buddy plays `captureFlash` (120 ms, scale 1.15, glow ×1.5). Means "Pip just looked". [PLAN M2.2]

#### U20 · Thinking / speaking
```
   thinking:   ◜◝   14 pt ring, trim 15–85 %, angular gradient clear→buddyColor,
               ◟     2.5 pt round stroke, 0.8 s per turn            [SRC]
   speaking:   ◣ with glow pulsing r8→12→8, 1.2 s                    [PLAN M2.5]
```
- Thinking from release until the **first audio plays** (not until the full answer). Then the triangle returns with the speaking pulse.

#### U21 · Pointing flight + bubble, U22 multi-point, U23 snap ring
Ref: `01-cursor-buddy-pointing-bubble-this-one-davinci-apr7.png`, `01-cursor-buddy-pointing-right-here-spotlight-settings-lifehacker.jpg`
```
            ╭──────────────────╮
   [target] ◣ │ right here!      │   bubble: buddyColor fill, white 11 medium,
   ┊ ring ┊   ╰──────────────────╯   6 pt radius, padding 8 × 4, glow r6 50 %
```
- Flight per `flight` token. The tip lands **+8 pt right, +12 pt below** the target, clamped 20 pt inside the screen [SRC].
- Bubble sits 6 pt right of the triangle, vertically centred on it. Max width 220 pt, one line, tail truncation.
- Text: Claude's label if it gave one (lowercase, ≤ 4 words), else a random line. Pip's set (rewritten, not upstream's): "right here!", "this one", "over here!", "click me", "found it", "here you go".
- Hold 3 s, fade 0.5 s, fly back. Moving the mouse > 100 pt during the return snaps to following [SRC].
- **U22 multi-point:** hops are sequential; each hop starts when its sentence starts playing; the bubble for hop *n* fades as hop *n+1* takes off. Max 5 hops; then fly home.
- **U23 snap ring** (when AX snapping found an element): a rounded rect around the element frame, 1.5 pt stroke `buddyColor`, radius = element radius or 6, inset −3 pt, fades in 0.15 s, holds 0.6 s, fades 0.3 s.

#### Welcome bubble
- First appearance only: "hey! i'm pip" typed at 30 ms/char, hold 2 s. [SRC pattern, Pip copy]

#### U26 · Error bubble
```
   ◣ ╭───────────────────────────────────────╮
     │ that key was rejected, check settings │   fill #E5484D, white 11 medium
     ╰───────────────────────────────────────╯   glow #E5484D 50 % r6
```
- Same geometry as the pointer bubble, `destructive` fill, triangle tinted to `destructive` for the duration. Spoken by the fallback voice. Hold 4 s (longer than points).
- Copy [PLAN M1.5]: "that key was rejected, check settings" (401) · "anthropic is busy, try again" (429/529) · "no internet?" · "that took too long" (20 s) · no key: "add a key in settings first!" · model downloading: "downloading my ears… one sec".

#### U24 · Set-of-marks (Debug only)
- Numbered chips at element centres: 16 pt circles, `buddyColor` 80 %, white 10 semibold monospaced digits. Shown only with Debug › Show marks.

#### U25 · Text composer + reply (double-tap ⌃)
Ref: `10-text-mode-reply-bubble-finder-lifehacker.jpg` (old light variant), `05-notch-chat-composer-keep-answers-short-v1.1.3.png` (today's dark composer)
```
   ◣  ╭──────────────────────────────────────╮
      │ ask pip…                        ↩    │  280 pt wide, 36 pt tall, pill
      ╰──────────────────────────────────────╯  #151515, 1 pt white 10 % stroke,
                                                 focus stroke buddyColor 60 %
   ◣  ╭──────────────────────────────────────╮
      │ Open Finder › Settings › Sidebar and │  reply: 320 pt max wide, #151515,
      │ tick "Hard disks".                   │  radius 12, padding 12, body 13,
      │                       1.1¢   Copy  ✕ │  card shadow
      ╰──────────────────────────────────────╯
```
- Composer 12 pt right of the buddy [PLAN]. Placeholder "ask pip…". ↩ send · ⇧↩ newline · Esc close. Grows to 5 lines then scrolls.
- Reply streams in token by token; Markdown bold/code allowed; max height 320 pt then scroll. Footer: cost chip (U27), **Copy** (text button, footnote, textSecondary → textPrimary on hover), ✕ 20 pt circle.
- Dark, not the light-blue card from 1.0.4: today's HeyClicky is dark everywhere.

#### U27 · Cost chip and budget toasts
- Under every answer (reply card footer, or 8 pt below the buddy for voice answers): "1.1¢" in caption, monospaced digits, textSecondary on `surface2` capsule, padding 6 × 2. Fades after 3 s [PLAN].
- Budget toast (notch card, §2.2 pattern C): 80 % → "you've used 80¢ of today's $1.00" + **Settings**; 100 % → "daily budget reached" + "switching to local models" or **Keep going** / **Stop for today** (depends on Settings › Cost).

#### U29 · Latency HUD (Debug)
- Bottom-left, 12 pt from the edges: `stt 210ms · ttft 840ms · first audio 1.31s`, caption monospaced, textSecondary on black 70 % capsule. [PLAN M2.8]

### 2.2 The notch (Pip's home) [PLAN M4]

Window: borderless non-activating `NSPanel` at `.statusBar + 1`, full width of the notch screen, 400 pt tall, click-through except over the black shape (hit-test toggles `ignoresMouseEvents`) [PLAN].

#### U2 · Collapsed
Ref: `04-notch-teaser-dark-panel-v1.0.15.png`
```
  ═══════════════════╗▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓╔═══════════════════   menu bar
                     ╚═══════════════╝   black shape = notchW × notchH,
                                         bottom corners 10, invisible
```
- A black shape exactly over the hardware notch, bottom radius 10 [PLAN]. Invisible by design.
- Hover target = the notch + 8 pt around it.

#### Hover (MVP; becomes quick peek in v1)
```
  ════════════╗ ◣            ▓▓▓▓▓▓▓▓▓▓▓            ◔ ╔════════════
              ╚══════════════════════════════════════╝
               ↑ 10 pt buddy mark        cost ring 14 pt ↑
```
- After 150 ms hover the shape grows 28 pt each side and 2 pt down (`islandGrow`): left wing shows a 10 pt buddy triangle (`buddyColor`, glow r4); right wing shows the cost ring. Click anywhere → panel (U6). Leaves 300 ms after the pointer leaves.
- **U5 cost ring:** 14 pt, 2 pt stroke, track white 15 %, fill `success` → `warning` at 80 % of the daily budget → `destructive` at 100 % [PLAN]. Tooltip "today $0.14 of $1.00".

#### U4 · The island: Listening / Thinking / Speaking
Ref: `04-notch-camera-island-listening-thinking-speaking-v1.1.5.gif` (pixel-measured: HeyClicky's island grows ≈ 5.0× its idle width for Listening and ≈ 3.7× for Thinking/Speaking, and ≈ 1.27× in height; 70 ms frames; ≈ 0.42 s per transition).
```
 Listening
 ════╗ Listening              ▓▓▓▓notch▓▓▓▓              ▁▃█▃▁ ░╔════
     ╚══════════════════════════════════════════════════════════╝
      ← wing 104 pt →                                ← wing 104 pt → (glow ░)
 Thinking
 ═══════╗ Thinking         ▓▓▓▓notch▓▓▓▓         ● ● ● ░╔═══════
        ╚═══════════════════════════════════════════════╝   wings 76 pt
 Speaking
 ═══════╗ Speaking         ▓▓▓▓notch▓▓▓▓         ▃▆▂▅▃ ░╔═══════
        ╚═══════════════════════════════════════════════╝   wings 76 pt
```
- Shape: black, top flush with the screen edge with 6 pt concave `notchEar`s, bottom corners fully round (radius = height / 2). Height = `notchH + 6` [EST from 1.27×]. Width = `notchW + 2 × wing`; wing = **104 pt** Listening, **76 pt** Thinking/Speaking [EST, keeps HeyClicky's 478 : 350 ratio].
- **Label** (left wing): "Listening" / "Thinking" / "Speaking", 13 semibold, white, leading inset 16 pt, vertically centred on the *visible* part below the menu-bar baseline (i.e. at `notchH / 2 + 3`).
- **Indicator** (right wing, trailing inset 16 pt):
  - Listening: 5 bars, 3 pt wide, 3 pt gaps, height 4–16 pt from mic level, cyan `#5FE8F5`, round caps.
  - Thinking: 3 dots, 5 pt, 5 pt gaps, magenta `#EC7CD8`; each pulses opacity 0.3 → 1 → 0.3 over 0.9 s, staggered 0.15 s.
  - Speaking: 5 bars like Listening, orange `#FCA858`, driven by the TTS output level (fallback: a looping 4-step pattern at 8 fps).
  - State glow: §1.5 "Island state glow" behind the indicator.
- Transitions: idle → Listening on key-down; Listening → Thinking on release; Thinking → Speaking when the first audio plays; Speaking → collapsed 0.4 s after audio ends. Width changes use `islandGrow`; label/indicator cross-fade (`islandContent`).
- Text mode (no voice): Thinking → collapsed when the reply bubble shows.
- Errors: the island shows "Oops" + a 6 pt `destructive` dot for 2 s, then collapses (the cursor shows the full error bubble).
- **Full-screen apps:** collapsed shape hidden; the island appears only for the three states [PLAN M4.5].
- **Accessibility:** VoiceOver announces "Pip is listening / thinking / speaking".

#### U6 · Notch panel (click the notch) — tabs Home / Agents / Settings
Ref: `04-notch-panel-home-tab-cursor-color-dock-clicky-may13.png`, `04-notch-panel-agents-tab-may13.png`, `04-notch-panel-cursor-color-yellow-selected-may13.png`
```
 ══════════╗                ▓▓▓▓notch▓▓▓▓                ╔══════════
           ║ ⌂ Home   ✦ Agents                  ⚙ Settings ║ 44 pt tab bar
           ║─────────────────────────────────────────────── ║
           ║ ● Ready                         today 14¢ · ◔  ║ status row 28
           ║                                                ║
           ║ Hold [⌃ control] + [⌥ option] to talk.         ║ bodyEmph 13
           ║ Or tap control twice to type.                  ║ footnote secondary
           ║                                                ║
           ║ ┌ 🔑 missing-key card (U7), only when no key ─┐ ║
           ║ └─────────────────────────────────────────────┘ ║
           ║ PERMISSIONS (only while something is missing)  ║
           ║ ⚠ Screen Recording …                 ( Grant ) ║
           ║                                                ║
           ║ CURSOR                                         ║
           ║ ┌────┐ ┌────┐ ┌────┐ ┌────┐ ┌────┐ ┌────┐      ║ 6 tiles 52×40
           ║ │ ◣  │ │ ◣  │ │ ◣  │ │ ◣  │ │ ◣  │ │ ◣  │      ║ r12
           ║ └────┘ └────┘ └────┘ └────┘ └────┘ └────┘      ║
           ║                                                ║
           ║ [One key · Anthropic ▾]         ( Hide cursor ) ║ preset chip / pill
           ╚═══════════════════════════════════════════════╝  bottom r20
```
- **Size:** 440 pt wide [EST: HeyClicky's panel is about 1.5× its 290 pt quick peek; this overrides M4.3's 360 pt], height fits content, max 560 pt then scroll. Grows out of the notch (`panelDrop`), centred on the notch, top flush with the screen top, `notchEar`s, bottom radius 20.
- The top `notchH` pt is the hardware notch: the tab bar sits **below** it (tab bar top = `notchH`). On the pill fallback the tab bar starts 8 pt below the pill.
- **Tab bar** (44 pt): icon 13 + label 13 semibold; inactive `textSecondary`, active `textPrimary` + a 2 pt × 16 pt `accent` underline 6 pt below the label [EST]. Home and Agents left (gap 20), Settings right. Agents tab is **hidden until M8**; in the MVP the bar is `Home … ⚙ Settings`.
- **Status row:** 8 pt status dot with glow (grey = cursor hidden, `success` ready, `statusActive` busy, `warning` needs setup) [SRC], then "Ready" / "Listening" / "Thinking" / "Speaking" / "Needs a key" / "Needs permissions" in footnote secondary. Right: "today 14¢" caption monospaced + the 14 pt cost ring.
- **Keycap chips:** height 22, padding 8 × 0, `surface2` fill, 1 pt `borderSubtle` stroke, radius 6, `keycap` type: "⌃ control", "⌥ option". Reflect the chosen shortcut (M5.2).
- **Cursor tiles:** 6 tiles 52 × 40, gap 8, radius 12, fill `surface1`, 1 pt `borderSubtle`; a 16 pt triangle in each colour, centred, with its glow. Selected: 2 pt stroke + inner glow in that colour (§1.5). The custom tile shows a rainbow ring (SF Symbol `paintpalette`) and opens a ColorPicker popover. Clicking changes the live buddy immediately (it plays the capture flash so you can see it).
- **Preset chip:** capsule 24 pt tall, `surface2`, "One key · Anthropic" / "Fully local" / "Custom" + chevron; opens a menu.
- **Hide cursor pill:** secondary pill (see §2.9 buttons), toggles "Hide floating cursor". When hidden, label reads "Show cursor".
- **Footer** (below a divider): "v0.1.0" caption tertiary left; **⏻ Quit Pip** footnote secondary right. 
- Close: click outside, Esc, the hotkey, or clicking the notch again. 0.3 s delay on outside clicks, and never while a system permission sheet has focus [SRC].

**Settings tab:** the same panel shows a list of Settings pages (§2.6); tapping one pushes the page inside the panel with a back button (HeyClicky style, `12-settings-voice-speech-speed-v1.0.45.png`). Pages that need a lot of room (Providers & Keys, Cost table, Privacy) also have an "Open in window" icon button (`arrow.up.forward.app`) that opens the Settings window with the same views.

**Agents tab (v1, M8):** list of agent cards (V15) grouped under micro labels "RUNNING", "TODAY", "EARLIER".

#### U7 · Missing-key card
```
 ┌──────────────────────────────────────────────────┐
 │ 🔑  Add your Anthropic key to start              │ headline 14
 │     Pip uses your own key. You pay Anthropic     │ caption secondary
 │     directly, about 1¢ per question.             │
 │                                                  │
 │     ( Add key )   ( Use local models )           │ white pill + secondary pill
 └──────────────────────────────────────────────────┘
```
- In the Home tab above everything else when no usable provider is configured: `surface1`, radius 16, padding 16, 1 pt `warning` 40 % stroke. The key glyph is SF Symbol `key.fill` in `warning`, 16 pt (not an emoji in the shipped UI).
- **Add key** → Settings › Providers & Keys with the paste sheet open. **Use local models** → switches preset to Fully local (M2.3+; before that, disabled with tooltip "coming in 0.0.3").
- Also shown as a **notch card** (pattern C) when the user holds ⌃⌥ without a key, together with the cursor bubble "add a key in settings first!".
- Copy is [PLAN M1.4] with "≈1¢" spelled "about 1¢" (screen readers).

#### Notch cards (pattern C) — U30 What's new, V6 Muted, budget, update
Ref: `04-notch-card-whats-new-v1.0.47.png`, `04-notch-card-mac-muted-clipboard-v1.0.48.png`
```
 ══════════╗              ▓▓▓▓notch▓▓▓▓              ╔══════════
           ╚═══════════════════════════════════════════╝
             ╭───────────────────────────────────────────╮  8 pt gap
             │ ┌──┐ Pip updated            (See what's new ↗)  ⊗│
             │ └──┘ You're on v0.1                        │
             ╰───────────────────────────────────────────╯
```
- Hangs 8 pt below the notch (or pill), centred. Width 380 pt [EST], height 64 (one-row) or auto. `card` fill, radius 16, card shadow (cards are *not* hardware, so they get a shadow), `cardIn` motion.
- Left: 40 pt icon tile (radius 10, `surface2`) with the Pip mark or an SF Symbol. Text: line 1 footnote secondary ("Pip updated"), line 2 `cardTitle` ("You're on v0.1").
- Right: primary white pill 32 pt tall (13 semibold, `textOnLight`, trailing `arrow.up.right` 11 pt). Close ⊗: 22 pt circle `closeButton`, ✕ 10 semibold `#A9A9AE`, 8 pt from top/right.
- Auto-dismiss: info cards after 8 s (pause while hovered); action cards stay until acted on.
- Copy:
  - U30: "Pip updated" / "You're on v0.1" / **See what's new**. Update available (M5.8): "Pip 0.1.1 is out" / "Your settings and key stay put." / **Open release page**.
  - V6 muted (centred layout, like the ref): title "Your Mac is muted", body "The answer is on your clipboard. Press ⌘V to paste.", pill **🔊 Unmute** (`speaker.wave.2.fill`).
  - Budget: see U27.

#### U3 · Floating pill (no notch, external display, lid closed)
```
                ╭───────────────────────────────╮   200 × 32 pt, black 92 %
                │ ◣                             │   r16, 6 pt below menu bar
                ╰───────────────────────────────╯
 Listening:  ╭─────────────────────────────────────╮  grows to 240 pt
             │ ◣  Listening               ▁▃█▃▁  │
             ╰─────────────────────────────────────╯
```
- 200 × 32, black 92 % + blur, radius 16, centred horizontally, 6 pt below the menu bar, on the display with the pointer [PLAN]. 1 pt white 10 % stroke (unlike the notch, it floats, so it needs an edge).
- Left: 10 pt buddy triangle (leading 12). States: pill widens to 240 pt (spring), label at 34 pt leading, indicator trailing 12; same colours and indicators as U4. Hover: cost ring appears on the right. Click: the notch panel drops from the pill (same view, top radius 16 instead of ears).
- Debug › "Force pill mode" shows it on notch Macs.

#### U1 · Minimal menu-bar item
- 18 × 18 template Pip mark (§1.9). Plain `NSMenu`: **Open Pip** · **Settings…** (⌘,) · **Check for updates…** · separator · **Quit Pip** (⌘Q). ⌥-click: **Debug** submenu (Show latency HUD, Save captures, Copy debug log, Simulate error ▸, Force pill mode, Show marks). Hidden when Settings › General › "Show in menu bar" is off [PLAN].
- While busy, the template icon is replaced by a tiny animated 3-bar glyph for Listening/Speaking (template too, so it stays monochrome) [EST].

### 2.3 v1 notch surfaces

#### V1 · Quick peek (hover 250 ms)
Ref: `04-notch-quick-peek-clickys-list-v1.0.52.png` (1440 × 932 capture, so measured in pt: panel ≈ 290 pt wide, rows 56 pt, titles 13 semibold, subtitles 11, footer pill ≈ 107 × 30)
```
 ══════╗          ▓▓▓▓notch▓▓▓▓          ╔══════
       ║ ◣ pip                    ⓘ  ⚙    ║  toolbar 44
       ║ ● ◉ Where's the wifi menu   17:23 ║  row 56: 6 pt unread dot,
       ║     Open Control Center, the…     ║  32 pt avatar, title, subtitle
       ║ ─────────────────────────────     ║
       ║   ◉ Explain this regex      16:02 ║
       ║   ◉ Agent: weekly digest    09:00 ║
       ║ ─────────────────────────────     ║
       ║ today 14¢ · month $2.30 (Open Home ↗)║ footer
       ╚══════════════════════════════════╝  bottom r12
```
- 360 × 220 pt [PLAN] (HeyClicky's is 290 × 400; ours is wider and shorter because it holds 3 rows). Grows from the hover wings. Unread dot 6 pt `buddyColor`. Avatar: chats use a 32 pt circle `surface2` with the screenshot thumbnail; agents use their colour triangle.
- Footer: cost caption + white pill **Open Home** (30 pt tall, 11 semibold, `arrow.up.left.and.arrow.down.right` icon). Click = Home sheet (V2).

#### V2 · Home sheet
Ref: `04-notch-home-v1.0.15-frame1.png`, `05-home-sheet-resizable-cloud-buddy-v1.0.51.png`, `05-notch-chat-composer-keep-answers-short-v1.1.3.png`
```
 ════╗                     ▓▓▓▓notch▓▓▓▓                     ╔════
     ║ ⌂ Home   ✦ Agents                         ⧉   ⚙        ║
     ║                                                         ║
     ║                Today 9:04                               ║ caption, centred
     ║        ┌──────────────────┐                             ║
     ║        │ [thumb 160×100]  │  where's the export button? ║ user bubble right
     ║        └──────────────────┘                             ║
     ║ ◣ Top right, the blue "Export" button.  📍Export  1.1¢   ║ Pip reply left
     ║                                                         ║
     ║  🎙 ╭──────────────────────────────────────────╮  ⬆     ║ composer
     ║     │ + ask pip…                            🔈 │        ║
     ║     ╰──────────────────────────────────────────╯        ║
     ╚═════════════════════════════════════════════════════════╝ r20
```
- 520 × 600 pt default, resizable from the 3 free edges (min 420 × 360, max 900 × 85 % screen height); double-click an edge resets [PLAN].
- Empty state (no chats yet): centred buddy triangle 32 pt with glow, the pill "hi, how can i help? ^_^" (Pip-speech style), and "Evening, {name}. Hold Control + Option and ask me anything on your screen." in footnote secondary. Name is optional (from macOS full name; first word).
- User bubble: `surface2`, radius 16 (4 on the tail corner), body 13. Pip reply: no bubble, text on black, with a 10 pt buddy triangle in the margin. 📍 chips: capsule `surface2`, footnote, `mappin` icon in `buddyColor`; click replays the flight.
- Composer: mic button 36 pt circle (fill `buddyColor` 80 %, glyph black), field pill 40 pt tall `surface1` with `+` attach badge, speaker toggle (read replies aloud), send ⬆ 32 pt circle (white when text present). Focus ring 1.5 pt `buddyColor` 60 %.
- ⧉ pops out to V3.

#### V3 · Home window + sidebar
Ref: `05-heyclicky-window-sidebar-agents-v1.1.2.png`, `05-home-clickys-sidebar-conversations-v1.0.49.png`
- Standard window 900 × 620, sidebar 240 pt (search field, **+** new chat, sections "Chats" and "Agents" from M8, rows 52 pt with 32 pt avatar + title 12 semibold + preview 11 + time 10). Main pane = the V2 view. Follows system light/dark; in light mode surfaces map to `#FFFFFF / #F5F5F7 / #E8E8ED` and text to `#1D1D1F / #6E6E73`. Open with ⌃⌘A [PLAN].

#### V4 · File drop target
Ref: `04-notch-drag-drop-file-v1.0.23-frame1.png`, `…frame2.png`
- While a file drag enters the top 60 pt of the notch screen, the island grows to 320 × (notchH + 64) with a 1.5 pt dashed `buddyColor` inner stroke and the text "drop to ask pip" (13 semibold) under the notch; on hover over the shape the stroke goes solid and the shape grows 8 pt. Dropped files show as 34 pt icon tiles; then the Home sheet opens with them as chips in the composer.

#### V5 · Captions bar
- Bottom centre, 48 pt above the Dock or screen bottom; max width 720; 2 lines, 15 pt medium white, black 70 % + blur, radius 12, padding 12 × 8. Fades 1 s after speech ends [PLAN].

#### V6 · Muted → clipboard card — see pattern C above.

### 2.4 Onboarding (U8, M5.4) — copy rewritten for Pip

Ref: `03-onboarding-this-is-how-you-talk-to-me-rev-kUz5.png`, `03-onboarding-im-curious-about-you-rev-kUz5.png`, `03-onboarding-pick-a-color-may13.png`, `03-onboarding-permissions-accessibility-prompt-rev-kUz5.png`

**Window chrome (all steps):** 520 × 420 pt [PLAN], centred, `background #101211`, radius 20, onboarding shadow, no titlebar, movable by background.
```
 ╭──────────────────────────────────────────────────────╮
 │ ← Back            ● ━ ● ● ● ●                 Skip   │  top bar 44: back (footnote
 │                                                      │  secondary), dots 6 pt
 │                 [illustration 120 pt]                │  #35363A, active = 18×6 capsule
 │                                                      │  in accent; Skip caption
 │                  Step heading here                   │  pageTitle 20 bold
 │        One or two lines of friendly explanation      │  body 13 secondary, centred,
 │                    that wraps nicely.                │  max 360 wide
 │                                                      │
 │                     ( Continue )                     │  white pill 36 tall, 140 min
 ╰──────────────────────────────────────────────────────╯
```
- Transitions between steps: content slides 24 pt + fades (0.3 s spring), the window resizes smoothly if a step needs more height.
- **Back** hidden on step 1. **Skip** only on steps 4–6 [PLAN]. Pressing Skip on step 6 asks inline: "skip the tour? you can replay it in Settings." **Skip** / **Stay** (Pip's take on HeyClicky's "are you sure?").

**Step 1 · Welcome**
- Illustration: the 16 pt buddy triangle, scaled ×4 (64 pt), with its glow, gently bobbing (2 pt, 2 s loop). Next to it a pointer bubble types "hey! i'm pip".
- Heading: "hi, i'm pip"
- Body: "i live next to your cursor and help with whatever's on your screen. i only look when you hold a hotkey."  [PLAN copy]
- Small print under the button (caption tertiary): "Open source · your own API key · no account"
- Button: **Let's go**

**Step 2 · Permissions** (live checklist; also §2.5)
- Heading: "a few permissions first"
- Body: "macOS asks for each one. you can change them any time in System Settings."
- 4–5 permission rows (§2.5), each turning green live. **Continue** enabled when the required ones are granted; "Screen Recording needs a restart" shows **Quit & reopen** instead.

**Step 3 · Choose a setup**
```
   ┌──────────────────────────┐  ┌──────────────────────────┐
   │ One key · Anthropic      │  │ Fully local              │  two cards 200 × 150,
   │ [Recommended]            │  │                          │  r16, surface1; selected:
   │ Claude + speech on this  │  │ Ollama or LM Studio.     │  2 pt accent stroke + glow
   │ Mac + local voice.       │  │ Free, private, slower.   │
   │ about 1¢ per question    │  │ $0                       │
   └──────────────────────────┘  └──────────────────────────┘
          More options (OpenAI, OpenRouter, custom URL) ›        caption link
```
- Heading: "how should i think?" · Body: "pick one. you can change it later."

**Step 4 · Add your key** (skipped for Fully local)
- Heading: "paste your anthropic key"
- Body: "get one at console.anthropic.com. it stays in your Mac's Keychain and only goes to Anthropic."
- Secure field 360 × 36 (`surface2`, radius 8, placeholder "sk-ant-…"), **Paste** small button inside the trailing edge, then **Test**. Result line: testing → spinner "checking…"; ok → `success` "✓ works! you're all set"; bad → `destructiveText` "that key didn't work. check it and try again."
- Link (caption, info): "How much will this cost?" → expands: "Most questions cost about 1¢. You can set a daily budget in Settings › Cost."

**Step 5 · Pick my colour**
- Heading: "pick my colour"
- Body: "tap one and i'll wake up in it."
- 6 round swatches 28 pt, gap 20; hover scales 1.1; click → the swatch "becomes" the buddy (it shrinks into a 16 pt triangle that flies to the pointer with the `flight` motion) and the illustration recolours. Then **Continue** appears.

**Step 6 · "i live in your notch now"**
- Heading: "this is how you talk to me"
- Key art: two big keycaps 64 × 44 ("⌃ control", "⌥ option") with a + between; they light up (`accent` stroke + glow) while the user actually holds them.
- Body: "hold both keys, ask out loud, then let go."
- Below: a sample bubble typing "hold control + option and ask me where the wifi settings are", then "waiting for you…" (caption tertiary, 3-dot pulse).
- On the first successful answer: "nice! that's all there is to it." then the button **Done**. On Done the window shrinks (0.5 s spring) and flies into the notch (or the pill); the island flashes once in `buddyColor`.
- "Replay the welcome tour" lives in Settings › General.

### 2.5 Permissions UI (onboarding step 2, notch panel, Settings › General)

Ref: `03-onboarding-permissions-accessibility-prompt-rev-kUz5.png`; upstream rows [SRC]
```
 PERMISSIONS
 ┌────────────────────────────────────────────────────────────┐
 │ 🎙  Microphone                                  ( Grant )  │ row 44, icon 14 warning
 │ ✋  Accessibility                  ( Find app ) ( Grant )  │
 │ ⬚●  Screen Recording                            ( Grant )  │
 │     Only takes a picture while you hold the hotkey          │ caption secondary
 │ 👁  Screen Content  (after Screen Recording)    ( Grant )  │
 │ 〰  Speech Recognition (Apple speech only)      ● Granted  │ success dot + text
 └────────────────────────────────────────────────────────────┘
```
- Row: icon 14 (amber `warning` until granted, then `success`), title bodyEmph 13, optional subtitle caption. Trailing: **Grant** = small accent capsule (padding 10 × 4, 11 semibold, white) [SRC]; **Find app** = outline capsule; granted = 6 pt `success` dot + "Granted" caption.
- Grant behaviour [SRC]: the first press fires the system prompt; later presses open the exact System Settings pane.
- **Drag-me helper (HeyClicky-style):** when Pip opens Privacy & Security › Accessibility or Screen Recording, a notch card (pattern C) appears: 40 pt Pip app icon tile that is **draggable** (`NSItemProvider` with the app URL) + "drag me into the list" (headline) + "then switch me on" (caption) + **Open** pill (re-opens the pane). It closes itself when the permission flips to granted, with a 1 s "✓ thanks!" state.
- Screen Recording granted but needs restart: subtitle turns `warningText` "Quit and reopen Pip to finish" + **Quit & reopen** pill.
- Notch panel: the PERMISSIONS block appears only while something is missing; the status dot is `warning` and the island never grows (key-down shows the cursor bubble "i need permissions first, click the notch").

### 2.6 Settings

**Where:** the notch panel's Settings tab (drill-in pages, HeyClicky style) **and** a Settings window (⌘,) that hosts the same SwiftUI pages in a sidebar layout, for long pages. One set of views, two hosts.

**Settings window:** 720 × 520, min 660 × 420 [current code], `background #101211`, hidden titlebar with traffic lights, `.preferredColorScheme(.dark)`. Sidebar 200 pt, `surface1`, rows 30 pt (icon 13 + label 13 medium), selected row `surface3` radius 8 with the icon in `accent`. Panes in this order: **General · Providers & Keys · Voice · Shortcuts · Cursor · Cost · Privacy · About** (+ **Debug** when ⌥ is held at open, or after "Show Debug settings" in About). v1 adds Dictation, Agents, Integrations, Routines.

**Page anatomy (both hosts)** — ref `12-settings-voice-speech-speed-v1.0.45.png`
```
 (‹)  Voice                                   ← back circle 28 pt (notch only), pageTitle 20 bold
 ─────────────────────────────────────────────
 SECTION LABEL                                ← micro 10, tertiary, 20 pt above
 ┌────────────────────────────────────────────┐
 │ Row title                       [control]  │ ← group: surface1, r12, rows 44,
 │ caption explaining the row                 │   dividers borderSubtle inset 16
 ├────────────────────────────────────────────┤
 │ Row title                       [control]  │
 └────────────────────────────────────────────┘
 Footnote under the group in caption secondary.
```
Controls: switches use `.tint(accent)`; pickers are menu-style capsules (`surface2`, radius 8, 28 pt tall); segmented choices are the **speed-pill** style below; buttons are pills (§2.9).

#### U10 · Providers & Keys
Ref (old model picker): `02-menubar-panel-active-model-picker-xda.png`
```
 Providers & Keys
 CLOUD
 ┌───────────────────────────────────────────────────────────┐
 │ ● Anthropic                          sk-ant-…x7Qa  (Test)  │ dot: success/warning/
 │   Key works · checked 2 min ago            (Change) (Remove)│ destructive/grey
 │ ─────────────────────────────────────────────────────────  │
 │ Model                                [Claude Sonnet 4.x ▾] │
 │ Fast model for simple questions (v1)          [  ⬤ off  ]  │
 └───────────────────────────────────────────────────────────┘
 ON THIS MAC
 ┌───────────────────────────────────────────────────────────┐
 │ ● Local (Ollama / LM Studio)            [Ollama ▾] (Test)  │
 │   Base URL   http://localhost:11434/v1                     │
 │   Model                                   [llama3.2 ▾]     │
 └───────────────────────────────────────────────────────────┘
 Keys are stored in your Mac's Keychain and only sent to the provider they belong to.
 Pip has no server.
```
- Provider row: 8 pt status dot (grey "No key", `warning` "Testing…", `success` "Key works", `destructive` "Key rejected"), provider name headline 14, masked key in SF Mono 12 secondary (`KeyMask`), actions as small pills. No key: one white pill **Add key**.
- **Paste-key sheet** (exists; restyle): 460 pt wide, `background`, radius 16; title "Add your Anthropic key" 17 bold; body caption; SecureField 36 pt; inline error in `destructiveText` ("That doesn't look like an Anthropic key. They start with sk-ant-."); buttons **Cancel** (secondary pill) **Save** (white pill, disabled 40 %).
- The model picker fills after a successful Test; until then caption "Press Test to load the models your key can use."

#### U11 · Voice (engine picker + voice picker + preview + speed)
Ref: `12-settings-voice-speech-speed-v1.0.45.png`. User decision 18 Dec: **Kokoro now, ElevenLabs later**; engines Kokoro / System / ElevenLabs.
```
 Voice
 PIP'S VOICE
 ┌───────────────────────────────────────────────────────────────┐
 │ Engine                                                        │
 │ ┌────────────────┐ ┌────────────────┐ ┌────────────────┐      │ 3 engine cards
 │ │ Kokoro         │ │ System         │ │ ElevenLabs     │      │ 1/3 width × 76,
 │ │ On this Mac    │ │ macOS voices   │ │ Cloud · your key│     │ r12, surface2;
 │ │ Free · natural │ │ Free · instant │ │ ~0.2¢/answer   │      │ selected = accent
 │ │ ✓ Downloaded   │ │                │ │ ( Add key )    │      │ stroke 2 + glow
 │ └────────────────┘ └────────────────┘ └────────────────┘      │
 │ ───────────────────────────────────────────────────────────── │
 │ Voice                      [af_heart · warm, US ▾]   ( ▶ )    │ menu picker + play
 │ Speed                                                          │
 │ (0.5×) (0.75×) ( 1× ) (1.25×) (1.5×)                           │ speed pills
 │ How fast Pip talks. Kicks in on the next reply.                │ caption secondary
 └───────────────────────────────────────────────────────────────┘
 LISTENING
 ┌───────────────────────────────────────────────────────────────┐
 │ Speech recognition           [On this Mac (Whisper) ▾]         │
 │ Model                        [base · 140 MB ▾]   ( Download )  │
 │ ▓▓▓▓▓▓▓▓▓▓▓░░░░░  Downloading base model… 63 %     ( Cancel )  │ U28
 │ Microphone                   [System default ▾]                │
 │ Captions while Pip talks (v1)                    [ ⬤ ]         │
 └───────────────────────────────────────────────────────────────┘
```
- **Engine cards:** title bodyEmph 13, subtitle caption secondary, a price/speed line caption tertiary, status at the bottom:
  - **Kokoro**: not downloaded → white pill **Download (≈80 MB)**; downloading → 4 pt progress bar (`accent` on `surface3`, radius 2) + "41 %" monospaced + ✕; ready → `success` "✓ Downloaded". Default engine once downloaded.
  - **System**: always available. If the best installed voice is a "compact" one, caption "Get better voices in System Settings › Accessibility › Spoken Content" with an **Open** link.
  - **ElevenLabs**: until a key exists, the card is dimmed (60 %) and shows a white pill **Add key** (opens the Providers paste sheet for ElevenLabs; card shows "coming later" tooltip until the adapter lands). It cannot be selected without a key.
- **Voice picker:** menu capsule listing the selected engine's voices: Kokoro → names with a 2-word descriptor ("af_heart · warm, US", "bf_emma · calm, UK"); System → installed voices grouped by language, Premium/Enhanced first; ElevenLabs → the account's voices. **▶ Preview** = 28 pt circle `surface3`, `play.fill` 11; while playing it becomes `stop.fill` with a 2 pt `accent` progress ring around it. Preview line: "hi! this is how i sound. ask me anything on your screen." at the current speed.
- **Speed pills:** 5 equal capsules filling the width, 32 pt tall [EST from 59 px @ 2×-ish], gap 8; unselected `surface2` + 1 pt `#3D3D3D`, label 13 semibold white; selected fill `accent` (the buddy colour, as in HeyClicky's red), no stroke. Values 0.5 / 0.75 / 1 / 1.25 / 1.5× [SHOT]. Copy rewritten: "How fast Pip talks. Kicks in on the next reply."
- **U28 model download:** progress row as drawn; the first time the user talks without a model, the cursor bubble says "downloading my ears… one sec" and the island shows Thinking.

#### U12 · Shortcuts (MVP presets; V7 recorder in v1)
```
 Shortcuts
 ┌───────────────────────────────────────────────────────────────┐
 │ Talk (hold)              [ [⌃ control] + [⌥ option]  ▾ ]      │ menu of presets:
 │                                                               │ ⌃⌥ · ⇧Fn · ⇧⌃ ·
 │ Type (text mode)         [ double-tap [⌃ control]    ▾ ]      │ ⌃⌥Space · ⇧⌃Space
 │ Open Home (v1)           [ [⌃] [⌘] [A] ]                      │
 └───────────────────────────────────────────────────────────────┘
 ⚠ HeyClicky uses ⌃⌥ too. Quit it, or pick another shortcut.      (only if HeyClicky is running)
                                                ( Reset to defaults )
```
- Values render as keycap chips (§2.2). The HeyClicky conflict line uses `warningText` and appears only when `com.humansongs.heyclicky` (bundle id to confirm) is running.
- **V7 recorder (v1):** clicking the chip area turns it into "Press keys…" with a pulsing `accent` stroke; Esc cancels; conflicts show inline "Already used by Spotlight".

#### U13 · Cursor
Ref: `04-notch-panel-cursor-color-yellow-selected-may13.png`
- Large live preview (`surface1` box 100 % × 120, a fake pointer with the buddy following a looping path), the 6 tiles + custom (as in the panel), switch **Hide floating cursor** with caption "Pip only appears while you ask something." Copy when turned on: bubble "okay, see you <3".

#### U9 · General
- Setup preset cards (same as onboarding step 3, smaller: 2 cards 50 % width × 96). Pointing precision [Fast · Precise] (speed pills style). Text mode voice [ ] "Read typed answers out loud". Show in menu bar [x]. Launch at login [ ]. **Replay the welcome tour**. **Check for updates** + result line "You're up to date (0.1.0)" / "0.1.1 is available → Open release page".

#### U14 · Privacy, U15 · Cost, U16 · About (short)
- **Privacy** [PLAN M5.6]: "Never capture these apps" token list (chips with app icons, + Add), Save captures for debugging switch, **Forget everything…** (destructive outline pill → confirm sheet "Deletes history, captures and cost logs. Your key stays in Keychain."), **Copy debug log**, and a "What leaves your Mac" box: `surface1`, 1 pt `info` 30 % stroke, lines with ✓/✗ that change with the preset (e.g. "✓ a screenshot, only while you hold the hotkey → Anthropic", "✗ nothing else, no analytics").
- **Cost** (BYOK meter, Pip-only): big number "today 14¢ of $1.00" (28 bold monospaced) with the ring at 40 pt; daily budget stepper; "When reached" [Switch to local · Stop and ask]; 30-day table (date · questions · tokens · cost), rows 28, monospaced, zebra `surface1`/clear.
- **About:** Pip mark 64 pt, "pip" wordmark, version, "Open source (MIT) · github.com/hoatinh-le/pip-mac", credits "Based on farzaa/clicky (MIT) by Farza Majeed. Not affiliated with HeyClicky or Humansongs Inc.", "Not Python's pip ^_^" (caption tertiary).

#### Debug (⌥ or hidden toggle)
```
 Debug
 ┌───────────────────────────────────────────────────────────────┐
 │ Show latency HUD                                    [ ⬤ ]     │
 │ Show set-of-marks                                   [   ]     │
 │ Save captures for debugging                         [   ]     │
 │ Force pill mode                                     [   ]     │
 │ Copy debug log                                   ( Copy )     │
 └───────────────────────────────────────────────────────────────┘
 SIMULATE ERROR
 ┌───────────────────────────────────────────────────────────────┐
 │ Key rejected (401)                                  ( Show )  │
 │ Busy (429/529)                                      ( Show )  │
 │ Offline                                             ( Show )  │
 │ Timeout (20 s)                                      ( Show )  │
 │ No key                                              ( Show )  │
 └───────────────────────────────────────────────────────────────┘
 Each button shows the bubble next to your cursor and speaks the line, without calling any provider.
```

### 2.7 v1 teach-mode overlays (M7) — short spec

- **V8 drawing shapes** (ref `10-draw-on-screen-pythagoras-proof-jul2026.png`, `10-draw-on-screen-hypotenuse-labels-jul2026.png`): hand-drawn look, 3 pt stroke, round caps, slight jitter (±1 pt), drawn on with a 0.4 s stroke-end animation. Colour = `buddyColor` by default; Claude may pick from red `#FF4045`, yellow `#FFD91A`, green `#00DF8A`. Ring, arrow (open head 10 pt), highlight (`buddyColor` 25 % fill, radius 4, auto-clears after 2 s), underline, label (13 semibold in a `buddyColor` capsule like the pointer bubble). Shapes stay while Pip talks; a **Clear** pill appears in the island's right wing while any drawing is on screen.
- **V9 walkthrough chip:** pill under the notch: "step 2 of 5 · Open the Export menu" (footnote) + **Skip** + **Stop**; target ring pulses `buddyColor`; correct click → 0.3 s `success` ring flash.
- **V10 paint trail:** 4 pt `buddyColor` 80 % stroke following the pointer while ⌃⌥ is held and the mouse button is down; fades 1.5 s after release [PLAN]. Ref `10-spatial-context-scribble-on-youtube-v1.0.33.png`.
- **V11 dictation HUD:** island label "Dictating" with the Listening bars (ref `11-dictation-notch-listening-v1.0.37.png`); a small pill above the caret (black 85 %, radius 10) shows the streaming text in 12 pt; hands-free pill "hands-free · Esc to stop".
- **V12 chips:** under the inserted text: "add 'Kubernetes' to dictionary?" **Add**; draft chips **Undo** · **make it shorter** · **more formal** (secondary pills, footnote).
- **V13 Settings › Dictation:** language, Clean up filler words, "No em dashes", Dictionary list.

### 2.8 v1 agents (M8) — short spec

- **V14 start toast:** pill under the notch, 5 s: "starting 'weekly digest'…" + a 5 s shrinking `accent` bar + **Cancel**. Ref `06-agents-reading-this-screen-pill-may16.png`.
- **V15 agent card** (ref `06-agents-card-researching-yc-running-may13.png`, `06-agents-result-card-organize-desktop-done-apr23.png`): 320 pt wide, `card` fill, radius 20, card shadow, stacked at the top-right 12 pt below the menu bar, gap 8. Header: agent colour triangle 12 pt + TITLE (micro-style uppercase 11 semibold, truncated) + status pill (**Running**: `warning` 20 % fill, `warning` text; **Done**: `successPillFill` + `success` text; **Needs you**: `info`) + ⊗. Body 13: live status line; thin 3 pt progress track. Files: 48 pt thumbnails pile (max 3 + "+2"). Done: summary + "Suggested next" chips (secondary pills, full width) + footer "Follow up" [Text field][🎙] and "✅ done · $0.12" caption monospaced. Collapsed form: a 28 pt coloured triangle badge on the right edge of the screen (ref `06-agents-hud-colored-triangles-top-right-apr23.png`).
- **V16 approval card:** same card, `info` 30 % stroke, title "pip wants to use Browser › click", body shows the exact action, buttons **Allow once** (white pill) · **Always for this tool** (secondary) · **Not now** (text). Ref `09-proactive-agent-cards-approve-deny-v1.0.33.png`.
- **V17 new agent sheet / agent page**, **V18 Settings › Agents**, **V19 Integrations**, **V20 Routines**: standard Settings pages (§2.6 anatomy); risk badges as capsules (low = `success`, medium = `warning`, high = `destructive`, all at 20 % fill with coloured text). Refs `06-clickys-new-clicky-conversation-v1.0.49.png`, `07-connectors-custom-mcp-form-v1.0.49.png`, `07-connectors-integrations-multi-account-v1.0.53.png`, `08-routines-ai-space-watch-v1.0.49.png`.

### 2.9 Shared components

| Component | Spec |
|---|---|
| **Primary pill** | height 32 (cards, settings) or 36 (onboarding); padding 16 × 0; `pillWhite` fill; 13 semibold `textOnLight`; optional SF Symbol 11 trailing/leading, gap 6; hover `#FFFFFF`, pressed scale 0.97 + `#E5E5EA`; disabled 40 % |
| **Secondary pill** | same size; `surface2` fill + 1 pt `borderSubtle`; 13 semibold `textPrimary`; hover `surface3` |
| **Accent capsule** (Grant only) | padding 10 × 4; `accent` fill (default blue `#2563EB` upstream; Pip uses `buddyColor`); 11 semibold white |
| **Text button** | footnote `textSecondary` → `textPrimary` on hover; icon 12 |
| **Close circle** | 22 pt (cards) / 20 pt (panels); `closeButton` fill; `xmark` 10 semibold `#A9A9AE` |
| **Keycap chip** | §2.2 |
| **Status dot** | 8 pt circle + same-colour glow r4 at 60 % [SRC] |
| **Section label** | `micro` style, `textTertiary`, 20 pt top / 8 pt bottom |
| **Progress bar** | 4 pt, radius 2, track `surface3`, fill `accent` |
| **Cost ring** | 14 pt / 2 pt stroke (40 pt / 4 pt in Settings › Cost) |

---

## 3. What differs from HeyClicky on purpose

| Area | HeyClicky | Pip | Why |
|---|---|---|---|
| Name, logo, mascot | "HeyClicky", white mark on blue sky, cloud / Puff-Pal characters with faces | "pip", triangle + dot mark on a dark squircle, the plain triangle buddy, no faces | not their brand; MIT triangle is fine to keep |
| Account & paywall | sign-in from the website, Free/Pro/Max, Stripe, "Invite & earn", usage reset for $10 | **none**: no account, no paywall, no referral. Billing screens (`13-*`) are dropped | BYOK, open source |
| Cost | a usage ring for plan quota | **BYOK cost meter**: cost ring (daily budget), per-answer "1.1¢" chip, today/month in the panel, Settings › Cost table and budget | you pay the provider directly, so show it |
| Keys | none visible | Providers & Keys page, missing-key card, key states | BYOK |
| Privacy copy | "we never look unless you press the hotkey" | the same promise **plus** a live "What leaves your Mac" box and "Never capture these apps" | trust is the selling point of an OSS clone |
| Onboarding | intro video, interview ("I'm curious about you"), "How'd you find us?", 2-minute tour, Farza's default Clickys | 6 short steps (welcome, permissions, setup, key, colour, talk), no interview, no video, no default agents | faster to first answer; no data collection |
| Voice | ElevenLabs only | engine picker Kokoro (local, default) / System / ElevenLabs (your key) | user decision 18 Dec |
| Notch state colours | cyan / magenta / orange | the same (fixed), see question D2 | looks like HeyClicky |
| Dictation, agents, routines | shipped | v1 (M7, M8) | scope |
| Characters, 3D models, suggestion cards, live mode, drive pill | shipped | not in MVP/v1 | scope |
| Copy | Farza's voice ("my lord, are you sure?", "Choose wisely.") | Pip's own lines in the same lowercase, cheeky tone; no copied strings | not their words |
| Feedback | "Got feedback? DM me" | About › "Report a bug" → GitHub issue | OSS |
| Menu-bar | notch-only since 1.0.27 | notch + pill fallback + a minimal menu-bar item (can be hidden) | guaranteed way to quit/open Settings |

---

## 4. Implementation order

### 4.1 QUICK VISIBLE WIN (do now, during M1/M2, ≈ 5 agent hours, one PR "ui: HeyClicky look, step 1")

The current Pip (main @ `d2c525a`) still shows the upstream look: `CompanionPanelView` (720 lines, 320 pt dropdown, "Hi, I'm Pip." intro, blue Start button, Sonnet/Opus segmented), and a default-styled light/dark `Form` Settings window (`App/Settings/SettingsView.swift`). Restyle these **in place**; M4 then moves the same view into the notch, so none of this work is thrown away.

1. **`DesignSystem.swift` tokens** (§1): add `notch`, `card`, `closeButton`, `pillWhite`, `textOnLight`, the 6 buddy colours, the 3 island colours, `buddyColor`/`accent` as an `@AppStorage`-backed value, the type styles, radii, motion constants. Add `PrimaryPillButtonStyle`, `SecondaryPillButtonStyle`, `KeycapChip`, `CloseCircleButton`, `StatusDot`, `SectionLabel`, `SpeedPills`. ≈ 1.5 h.
2. **`CompanionPanelView` → the Home tab look** (§2.2 U6): pure black, width 440, bottom radius 20, a tab bar (`Home · ⚙ Settings`; Settings tab can simply open the Settings window for now), status row, keycap chips line, the missing-key card (U7) in the new card style, the PERMISSIONS block in the new row style, the 6 cursor tiles (wire to the buddy colour now — M5.3 just adds the Settings page), the preset chip, **Hide cursor** pill, footer. Delete the intro paragraph and the Start button from the steady state (onboarding moves to M5.4). ≈ 2 h.
3. **Settings window dark + page anatomy** (§2.6): `.preferredColorScheme(.dark)`, `#101211`, hidden titlebar, sidebar style, grouped `surface1` sections; restyle **Providers & Keys** + paste sheet and **Debug**; add the **Voice** page in the new style while it is being built (M2.4–2.6, Kokoro engine card first). ≈ 1.5 h.
4. **Bubbles:** error bubble and pointer bubble already match upstream; only switch bubble colour to `buddyColor` and add the reply card style (U25) for text answers. ≈ 0.5 h (can slip).

Check: screenshot the panel next to `04-notch-panel-home-tab-cursor-color-dock-clicky-may13.png` and the Voice page next to `12-settings-voice-speech-speed-v1.0.45.png`.

### 4.2 Mapped to milestones

| Milestone | UI work (IDs) |
|---|---|
| **M1** (now) | quick win 1–3; U7 missing-key card, U26 error bubble restyle; Settings › Providers & Keys, Debug |
| **M2** | Settings › Voice with **engine picker (Kokoro / System / ElevenLabs "add key")**, voice picker + ▶ preview, speed pills (U11); U28 model download; U19 capture flash; U20 spinner-until-first-audio + speaking pulse; U29 latency HUD; Settings › General preset cards (U9 part) |
| **M3** | U21 bubble copy set, U22 multi-point hops, U23 snap ring, U24 set-of-marks |
| **M4** | U2 notch shell + `notchEar`s, U3 pill, U4 island states (with the measured widths/colours), hover wings + U5 cost ring, U6 panel hosting the restyled `CompanionPanelView` with `panelDrop`, U1 menu-bar item with the Pip mark, full-screen behaviour |
| **M5** | U25 composer + reply, U12 Shortcuts, U13 Cursor page, U8 onboarding (6 steps, §2.4) + §2.5 drag-me helper card, U14 Privacy, U15 Cost + U27 chips/toasts, U9 rest, U16 About, U30 cards, app icon + Pip mark final |
| **M6** | V1 quick peek, V2 Home sheet, V3 Home window, V4 drop target, V5 captions, V6 muted card, V7 shortcut recorder |
| **M7** | V8–V13 |
| **M8** | V14–V20, Agents tab appears in the notch panel |

Note: `build-steps.md` §4B lists **V1–V20**, not V1–V28; this spec covers all 20.

---

## 5. Open design questions (for the user)

- **D1 Notch panel width.** A) 360 pt as in the plan · B) **440 pt, closer to HeyClicky (recommended)** · C) 520 pt.
- **D2 Island colours.** A) **Fixed HeyClicky colours: cyan Listening, magenta Thinking, orange Speaking (recommended, most HeyClicky-like)** · B) everything in the buddy colour · C) Listening in buddy colour, the rest fixed.
- **D3 Where Settings live.** A) Settings window only · B) inside the notch panel only · C) **both: drill-in pages in the notch's Settings tab, plus the same pages in a ⌘, window for long pages (recommended)**.
- **D4 Cursor swatches.** A) HeyClicky's 4 (red, blue, yellow, green) · B) **6 = those 4 + purple, orange, plus Custom (recommended)** · C) the plan's 6 (blue, purple, pink, orange, yellow, green).
- **D5 Pip mark.** A) **triangle with a round "pip" dot on a dark squircle (recommended)** · B) plain triangle, no dot (closest to upstream, least distinctive) · C) commission a new mark later; use B until then.
- **D6 Text-mode reply style.** A) **dark card (today's HeyClicky, recommended)** · B) light-blue card like Clicky 1.0.4.
- **D7 Quick win now?** A) **yes, a restyle PR during M1/M2 (≈ 5 h, recommended)** · B) wait for M4 and do it all in the notch.

---
## Decisions (user, 18 Dec 2026)
| # | Decision |
|---|---|
| D1 | Notch panel width **440 pt** |
| D2 | Island colours **fixed HeyClicky cyan #5FE8F5 / magenta #EC7CD8 / orange #FCA858** |
| D3 | Settings in **both** the notch Settings tab (drill-in) and a ⌘, window |
| D4 | Cursor swatches: **red, blue, yellow, green + purple, orange + Custom** |
| D5 | Logo: **plain triangle for now**; a designed mark later (supersedes the triangle+dot proposal) |
| D6 | Text-mode reply: **dark card** |
| D7 | **Quick-win restyle now** (during M1/M2) |
