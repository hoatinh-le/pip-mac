# Prompts

Pip's prompts are plain Markdown files, so they are easy to read, review and change in a pull request.

| Prompt | File | Used for |
|---|---|---|
| Voice answers | [`Packages/PipCore/Sources/PipCore/Resources/prompts/voice-system.md`](../Packages/PipCore/Sources/PipCore/Resources/prompts/voice-system.md) | The system prompt for every push-to-talk question |

Placeholders are filled by `PromptBuilder` (PipCore):

- `{{app_name}}`: `pip`
- `{{screens}}`: "their screen", "their two screens", ...

A leftover or misspelled placeholder makes `PromptBuilderTests` fail, so it never reaches Claude. The files live inside PipCore because Swift packages can only bundle resources from their own folder.
