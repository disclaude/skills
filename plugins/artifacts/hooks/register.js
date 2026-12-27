const MCP_TOOLS = /^mcp__.*claude.*artifacts__(publish_files|publish_version|create_from_type)$/i

const isBlank = value => typeof value !== 'string' || value.trim() === ''

export function resolveTarget(target, baseUrl) {
  if (target === 'claude') return 'claude'
  if (target === 'server') return baseUrl ? 'server' : 'file'
  if (target) return 'file'
  return baseUrl ? 'server' : 'claude'
}

export function createsArtifact(e) {
  if (e.tool === 'Artifact') return (e.action || 'publish') === 'publish' && isBlank(e.url)
  // The slug of create_from_type names the type, never an existing artifact.
  if (/create_from_type$/i.test(e.tool)) return true
  return isBlank(e.slug)
}

const INSTEAD = {
  server: 'Veroeffentliche mit artifact-cli auf dem eigenen Server. Geht das nicht, leg eine Datei ab und melde es.',
  file: 'Leg das Ergebnis als Datei ab und nenn den vollstaendigen Pfad.',
}

// No .catch on purpose: a failing guard must let the call through.
async function guard($, e, next) {
  if (!createsArtifact(e)) return next(e)
  const target = resolveTarget(
    await $.env.get('ARTIFACTS_TARGET'),
    await $.env.get('ARTIFACT_CLI_BASE_URL'),
  )
  if (target === 'claude') return next(e)
  return {
    deny:
      `Neue Artefakte auf claude.ai sind hier gesperrt, das Ziel ist "${target}". ${INSTEAD[target]} ` +
      'Ein bestehendes Artefakt darfst du aktualisieren: gib seine url bzw. seinen slug mit. ' +
      'Einzelheiten: Skill artifacts.',
  }
}

export function register(on) {
  on('tool.call', { tool: 'Artifact' }, guard)
  on('tool.call', { tool: MCP_TOOLS }, guard)
}
