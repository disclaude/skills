import { expect, mock, test } from 'claude-code/testing'

const URL = 'https://artifacts.example.com'
const PAGE = 'https://claude.ai/artifact/abc'
const MCP = 'mcp__claude-artifacts__'

const BOTH = (target: string) => ({ ARTIFACTS_TARGET: target, ARTIFACT_CLI_BASE_URL: URL })

const TARGETS = [
  { name: 'nothing set', env: {}, blocks: false },
  { name: 'empty values', env: { ARTIFACTS_TARGET: '', ARTIFACT_CLI_BASE_URL: '' }, blocks: false },
  { name: 'claude', env: { ARTIFACTS_TARGET: 'claude' }, blocks: false },
  { name: 'claude before address', env: BOTH('claude'), blocks: false },
  { name: 'address only', env: { ARTIFACT_CLI_BASE_URL: URL }, blocks: true, says: 'artifact-cli' },
  { name: 'server', env: BOTH('server'), blocks: true, says: 'artifact-cli' },
  { name: 'server without address', env: { ARTIFACTS_TARGET: 'server' }, blocks: true, says: 'als Datei' },
  { name: 'file', env: { ARTIFACTS_TARGET: 'file' }, blocks: true, says: 'als Datei' },
  { name: 'file before address', env: BOTH('file'), blocks: true, says: 'als Datei' },
  { name: 'unknown value', env: BOTH('Server'), blocks: true, says: 'als Datei' },
]

const CREATES = [
  { tool: 'Artifact', file_path: 'a.html' },
  { tool: 'Artifact', action: 'publish', file_path: 'a.html', url: ' ' },
  { tool: 'Artifact', action: 'publish', type_url: PAGE },
  { tool: `${MCP}publish_files`, files: [], title: 'A' },
  { tool: `${MCP}publish_version`, content: '<!DOCTYPE html>', title: 'A' },
  { tool: `${MCP}create_from_type`, slug: 'type' },
  { tool: 'mcp__claude_ai_Claude_Artifacts__publish_files', files: [] },
]

const PASSES = [
  { tool: 'Artifact', action: 'publish', file_path: 'a.html', url: PAGE },
  { tool: 'Artifact', action: 'read', url: PAGE },
  { tool: 'Artifact', action: 'list' },
  { tool: `${MCP}publish_files`, files: [], slug: 'abc', base_version: '1' },
  { tool: `${MCP}publish_version`, content: '<!DOCTYPE html>', slug: 'abc' },
  { tool: `${MCP}list_artifacts` },
  { tool: 'mcp__other__publish_files', files: [] },
]

for (const target of TARGETS) {
  test(target.name, async ($, on) => {
    mock.env(on, target.env)
    const reached: string[] = []
    on('tool.call', (_, e) => {
      reached.push(e.tool)
      return { result: 'ok' }
    })
    for (const call of CREATES) {
      const answer = await $.tool.call(call)
      if (target.blocks) expect(answer.deny).toContain(target.says)
      else expect(answer.deny).toBeUndefined()
    }
    expect(reached).toHaveLength(target.blocks ? 0 : CREATES.length)
    for (const call of PASSES) expect((await $.tool.call(call)).deny).toBeUndefined()
  })
}
