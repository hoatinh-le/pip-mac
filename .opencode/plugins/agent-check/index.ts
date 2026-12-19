// OpenCode plugin: after every file edit, run scripts/agent-check.sh fast on the
// changed files and, when it fails, append the errors to the tool result so the
// agent sees them straight away. Same script as the Claude Code and git hooks.
import { spawnSync } from "node:child_process"
import path from "node:path"

const editingToolNames = new Set(["edit", "write", "multiedit", "patch", "apply_patch"])

function changedFilesFrom(toolInput: unknown): string[] {
  const changedFiles = new Set<string>()
  if (toolInput && typeof toolInput === "object") {
    const inputFields = toolInput as Record<string, unknown>
    for (const key of ["filePath", "file_path", "path"]) {
      if (typeof inputFields[key] === "string") changedFiles.add(inputFields[key] as string)
    }
    const patchText = [inputFields.patchText, inputFields.patch, inputFields.input].find((value) => typeof value === "string")
    if (typeof patchText === "string") {
      for (const match of patchText.matchAll(/\*\*\* (?:Add|Update|Delete) File: (.+)/g)) changedFiles.add(match[1].trim())
    }
  }
  return [...changedFiles]
}

function runFastCheck(projectDirectory: string, changedFiles: string[]): string | undefined {
  if (changedFiles.length === 0) return undefined
  const checkResult = spawnSync(path.join(projectDirectory, "scripts/agent-check.sh"), ["fast", ...changedFiles], {
    cwd: projectDirectory,
    encoding: "utf8",
    timeout: 600_000,
  })
  if (checkResult.status === 2) return String(checkResult.stderr)
  return undefined
}

function appendToResult(result: any, problemReport: string) {
  const notice = `\n\n${problemReport}`
  if (typeof result?.content === "string") result.content += notice
  else if (Array.isArray(result?.content)) result.content.push({ type: "text", text: notice })
  else if (typeof result?.output === "string") result.output += notice
}

export default {
  // OpenCode 2 plugin API
  id: "agent-check",
  async setup(ctx: any) {
    const projectDirectory: string = ctx.location?.directory ?? process.cwd()
    await ctx.tool.hook("execute.after", (event: any) => {
      if (event.status !== "completed" || !editingToolNames.has(String(event.tool).toLowerCase())) return
      const problemReport = runFastCheck(projectDirectory, changedFilesFrom(event.input))
      if (problemReport) appendToResult(event.result, problemReport)
    })
  },
  // OpenCode 1 plugin API
  async server(pluginInput: any) {
    const projectDirectory: string = pluginInput?.directory ?? process.cwd()
    return {
      "tool.execute.after": async (toolCall: any, toolOutput: any) => {
        if (!editingToolNames.has(String(toolCall.tool).toLowerCase())) return
        const problemReport = runFastCheck(projectDirectory, changedFilesFrom(toolCall.args ?? toolOutput?.metadata))
        if (problemReport) appendToResult(toolOutput, problemReport)
      },
    }
  },
}
