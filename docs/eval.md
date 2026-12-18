# Pointing eval

How often does Pip's buddy land on the right control? This eval measures it instead of guessing (milestone M3.6).

## How it works

- **A case** is one moment on your screen:
  - a question you would ask Pip ("how do I export this as a PDF?");
  - the screenshot, exactly as Pip would send it (1280 px, JPEG);
  - the accessibility snapshot of the app in front;
  - **the ground truth**: the accessibility frame of the element you named and hovered.
- **A run** asks a model every question, with the same prompt Pip uses. It then turns the first `[POINT]` of each answer into a screen point, the way the app does. Each mode is run separately:
  - **Raw**: the model's coordinates as they are;
  - **Snap**: coordinates, then snapped to the best-matching control (score 0.6 × label + 0.4 × distance ≥ 0.7);
  - **Marks**: numbered marks drawn on the screenshot; the model answers `[POINT:#17]`.
- **A hit** is a point inside the target's frame, with 4 pt of grace. No point, or `[POINT:none]`, is a miss.
- The code lives in:
  - `Packages/PipCore/Sources/PipCore/Pointing/PointingEval.swift` (hit maths, tested in `PointingEvalTests`);
  - `Tools/PointingEval/` (the `pointing-eval` command-line tool).

## Capturing cases (about 1 minute each)

One-time setup in System Settings › Privacy & Security, so the tool can see the screen:
- turn **Terminal** on under **Accessibility**;
- turn **Terminal** on under **Screen & System Audio Recording**.

Then, for each case:

```sh
cd ~/Developer/pip-mac
scripts/capture_eval_case.sh
```

1. Type the question, e.g. `how do I share this page?`, and press Return.
2. Type the element's name **as the app shows it**, e.g. `Share`, and press Return.
3. You have 5 seconds: switch to the app and **hold the mouse over the element**. Don't click.
4. The tool says `✅ Case N saved: Safari · "how do I share this page?" → "Share" (AXButton, 28×24 pt)`.
   - If several elements share the name and you weren't hovering one, it lists them and asks for a number.
   - Use `--delay 10` for a longer countdown, e.g. to open a menu first.

Aim for 60 cases across the apps you use (Finder, System Settings, Safari, Xcode, Keynote, VS Code…). Mix the question types:
- menus ("where do I turn on dark mode?");
- toolbar buttons;
- sidebar items;
- small icons;
- things on a second screen, if you have one.

**Privacy:** cases are saved in `evals/pointing/local/`, which git ignores, because they are pictures of your screen. Look at a case before sharing it.

Checking cases:

```sh
Tools/PointingEval/.build/release/pointing-eval list --cases evals/pointing/local
Tools/PointingEval/.build/release/pointing-eval show --cases evals/pointing/local --id <id>
```

`show` opens the screenshot in Preview with a green box around the ground truth. Spot-check about 10. To drop a bad case, delete its line from `evals/pointing/local/cases.jsonl`.

## Running

```sh
scripts/run_eval.sh local qwen3-vl:8b-instruct         # free, on this Mac (Ollama must be running)
scripts/run_eval.sh anthropic claude-sonnet-4-6        # your Anthropic key, about 1–2 USD for 60 cases × 3 modes
```

- Options:
  - `--modes marks` or `--modes raw,snap` to run fewer modes;
  - `--limit 10` to run only the first 10 cases.
- The Anthropic run reads the key Pip saved in your Keychain. macOS asks once whether `pointing-eval` may use it: click **Allow**. The key is never printed or saved anywhere else.
- Results go to `evals/pointing/local/results/`:
  - a markdown table;
  - a `.jsonl` file with every answer.

## Targets and results

Targets for v0.0.4: **≥ 80 % for One key – Anthropic** (Snap) and **≥ 60 % for Fully local** (Marks).

| Setup | Raw | Snap | Marks |
|---|---|---|---|
| *(filled in after the 60-case run)* | | | |

**Smoke test, 18 Dec 2026** (2 cases in Chrome, not a score):
- qwen3-vl:8b-instruct hit both with Marks.
- It missed both in Raw and Snap: it pointed at a "history" link inside the web page instead of the History menu, and answered "press ⌘T" with no point.

This is why Auto uses Marks for local models.
