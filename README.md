# skills

Shared skills for Claude Code, distributed as a plugin marketplace: how software is planned, written, checked, delivered
and documented. Every repository turns on what it needs. **Preview:** names and rules may still change. The skills are
written in German.

## Plugins

| Plugin | Content | Needs |
|---|---|---|
| `artifacts` | Publish finished work as a page: on your own server, as a Claude artifact, or as a file | – |
| `astro` | What Astro does differently, on top of software-engineering, typescript and solid | `software-engineering`, `solid`, `typescript` |
| `background-supervision` | Notice when a background run or a sub-agent hangs or goes in circles | – |
| `build` | Build, test and lint with the commands of the repository, in its container, never guessed | – |
| `ci` | When a CI run starts, what it publishes and how it stays fast, for GitHub, Gitea and Bitbucket | – |
| `docker` | Compose for local services and servers, PostgreSQL backup and restore, reverse proxy and tunnel | – |
| `docs` | Where project knowledge lives in .docs/ and what each kind of note looks like | – |
| `git` | Commits, branches, worktrees, merging, protection against data loss and git-crypt | – |
| `golang` | What Go does differently, on top of software-engineering | `software-engineering` |
| `hardening` | Isolated devcontainers and small production images, with templates for Go, Java and Node | – |
| `instructions-review` | Keep every CLAUDE.md short and prove that no rule got lost | – |
| `java` | What Java does differently, on top of software-engineering | `software-engineering` |
| `react` | What React does differently, on top of software-engineering and typescript | `software-engineering`, `typescript` |
| `review-code` | Review code before the merge: correctness, rules of the repository, shared rules | – |
| `review-ui` | Review visible changes before the merge: states, screenshots, design, approval | `review-code` |
| `runner-check` | Show at session start how full the disk is, what grows and what ended sessions left behind | – |
| `software-engineering` | Common rules for design, code, operations and delivery, in any language | – |
| `solid` | What Solid does differently, on top of software-engineering and typescript | `software-engineering`, `typescript` |
| `spec` | What gets built: changes, requirements and scenarios in OpenSpec format, without its CLI | `traceability` |
| `swift` | What Swift and SwiftUI do differently, on top of software-engineering | `software-engineering` |
| `traceability` | Requirements and tests linked both ways, with a check for the build | – |
| `typescript` | What TypeScript does differently, on top of software-engineering | `software-engineering` |
| `wayfinder` | Turn an unclear undertaking into a map of open questions and resolve them one by one | – |

- "Needs" lists what else a repository has to turn on. Everything else works on its own: where a skill mentions another
  one, it says what to do without it.
- Each plugin holds one skill of the same name. The one in `instructions-review` is called `claude-md-review`, because
  plugin names that start with `claude-` are reserved.
- `artifacts`, `instructions-review` and `runner-check` also bring a hook. It runs only where the plugin is turned on.

## Once per machine

This installs every plugin and turns none on. Run it **outside of any repository**: inside a repository that already
turns plugins on, the same commands would turn them on in your personal settings, and with that everywhere. On Windows,
use Git Bash.

```bash
marketplace=disclaude
claude plugin marketplace add https://github.com/disclaude/skills.git
for plugin in \
  artifacts astro background-supervision build ci docker docs git golang \
  hardening instructions-review java react review-code review-ui runner-check \
  software-engineering solid spec swift traceability typescript wayfinder
do
  claude plugin install "$plugin@$marketplace" --scope user
done
```

Run it again when a new plugin appears in the table. Installed plugins stay as they are.

## Once per repository

Commit this as `.claude/settings.json`, here for a Go backend:

```json
{
  "extraKnownMarketplaces": {
    "disclaude": {
      "source": { "source": "git", "url": "https://github.com/disclaude/skills.git" },
      "autoUpdate": true
    }
  },
  "enabledPlugins": {
    "artifacts@disclaude": true,
    "background-supervision@disclaude": true,
    "build@disclaude": true,
    "ci@disclaude": true,
    "docker@disclaude": true,
    "docs@disclaude": true,
    "git@disclaude": true,
    "golang@disclaude": true,
    "hardening@disclaude": true,
    "instructions-review@disclaude": true,
    "review-code@disclaude": true,
    "runner-check@disclaude": true,
    "software-engineering@disclaude": true,
    "spec@disclaude": true,
    "traceability@disclaude": true,
    "wayfinder@disclaude": true
  },
  "skillListingBudgetFraction": 0.03
}
```

For a React frontend, only the list differs:

```json
  "enabledPlugins": {
    "artifacts@disclaude": true,
    "background-supervision@disclaude": true,
    "build@disclaude": true,
    "ci@disclaude": true,
    "docs@disclaude": true,
    "git@disclaude": true,
    "hardening@disclaude": true,
    "instructions-review@disclaude": true,
    "react@disclaude": true,
    "review-code@disclaude": true,
    "review-ui@disclaude": true,
    "runner-check@disclaude": true,
    "software-engineering@disclaude": true,
    "spec@disclaude": true,
    "traceability@disclaude": true,
    "typescript@disclaude": true,
    "wayfinder@disclaude": true
  },
```

- **List the plugins from the column "Needs" as well.** Installing a plugin installs them too, but turns none on, and a
  plugin does not load while one of them is off.
- `skillListingBudgetFraction` matters for sessions with a context window of 200,000 tokens. By default the descriptions
  of all skills share 1 % of the window. There the skills built into Claude Code use that up, the descriptions of all
  others are dropped, and Claude no longer knows when to load them. With 1,000,000 tokens the default is enough.

Add this line to the `CLAUDE.md` of the repository, with the skills of its language. It makes Claude load the skills,
and stop where they are missing:

```markdown
- Vor jeder Code-Arbeit: Skills `software-engineering` und `golang` laden. Fehlt einer in der Liste deiner Skills,
  aendere nichts und sag dem User, dass er einmal je Rechner ausserhalb eines Repos die Befehle aus „Once per machine“
  in https://github.com/disclaude/skills ausfuehren muss.
```

## Updates

With `autoUpdate`, new versions arrive on their own, but only in interactive sessions: up to ten minutes after the first
message, and they apply from the next session on. Every commit on `main` is a new version. To update by hand:

```bash
claude plugin marketplace update disclaude
claude plugin update golang@disclaude
```

## Limits

- **Claude Code on the web** does not see plugins installed on your machine, and the settings of a repository do not
  install them there. Add them to your account at [claude.ai/customize/plugins](https://claude.ai/customize/plugins)
  instead.
- **Headless runs** (`claude -p`, CI) load installed plugins but never install or update them. Run the commands from
  "Once per machine" there first.

## Contributing

Open an issue or a pull request that shows the rule with an example from the invented project `acme/shop`; names, paths
and addresses of real projects do not belong here. Run `claude plugin validate .` before you push.

## Origin and license

[MIT](LICENSE). `wayfinder` is adapted from [mattpocock/skills](https://github.com/mattpocock/skills), also MIT, and
carries [its license](plugins/wayfinder/skills/wayfinder/LICENSE) and the commit it is based on.
