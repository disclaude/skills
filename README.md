# skills

Shared skills for Claude Code, distributed as a plugin marketplace. **Preview:** names and rules may still change. The
skills are written in German.

| Plugin | Content |
|---|---|
| `software-engineering` | Common rules for design, code, operations and delivery, in any language |
| `golang` | What Go does differently, needs `software-engineering` |

## Once per machine

Run this outside of any repository:

```bash
claude plugin marketplace add https://github.com/ai-workspaces/skills.git
claude plugin install golang@ai-workspaces --scope user
```

`golang` brings `software-engineering` along. Both stay off until a repository turns them on.

## Once per repository

Commit this as `.claude/settings.json`, here for a repository with Go code:

```json
{
  "extraKnownMarketplaces": {
    "ai-workspaces": {
      "source": { "source": "git", "url": "https://github.com/ai-workspaces/skills.git" },
      "autoUpdate": true
    }
  },
  "enabledPlugins": {
    "software-engineering@ai-workspaces": true,
    "golang@ai-workspaces": true
  }
}
```

List both plugins: a dependency alone does not turn a plugin on.
