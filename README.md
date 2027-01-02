# TWD Skills for AI Coding Agents

Skills that let an AI coding agent write, run, and fix deterministic in-browser tests for SPAs with [TWD (Test While Developing)](https://github.com/BRIKEV/twd). They follow the open [Agent Skills](https://agentskills.io) format, so the same three skills work in Claude Code, Cursor, Codex, GitHub Copilot and any other agent that reads it.

TWD tests run inside the app's own dev server — your real app and component tree, with APIs mocked by a service worker. The agent runs them headlessly with `twd-cli`, which starts the app itself, so nothing needs a dev server up or a human watching a tab. This makes TWD **complementary to E2E tools like Playwright or Cypress**, not a replacement: use TWD for fast, deterministic component and page-level tests during development; use Playwright/Cypress for full end-to-end flows across real network requests and browsers.

## Installation

**Claude Code** — as a plugin:

```bash
claude plugin marketplace add BRIKEV/twd-ai
claude plugin install twd@twd-ai
```

**Cursor, Codex, GitHub Copilot and other agents** — with the [Agent Skills CLI](https://github.com/vercel-labs/skills), which copies the skills into the project (`.agents/skills/`) and links them for the agents you pick:

```bash
npx skills add BRIKEV/twd-ai
```

The repository also carries a root `plugin.json` in the [Agent Plugins](https://agent-plugins.org) format, for agents that install plugins from a repository.

## Invoking the Skills

| Skill | Claude Code | Other agents |
|---|---|---|
| `twd-setup` | `/twd:twd-setup` | `twd-setup` |
| `twd-ci-setup` | `/twd:twd-ci-setup` | `twd-ci-setup` |
| `twd` | Picked up on its own when you ask for testing work | The same |

Claude Code prefixes a plugin's skills with the plugin name. Other agents use the bare name with their own syntax, `/twd-setup` in most of them. The two setup skills are meant to be invoked by you; `twd` is chosen by the agent from your request.

## What's Included

### `twd-setup`

Interactive setup that detects your project configuration and generates `.agents/twd-patterns.md` — a project-specific config file the TWD agent reads for every test run.

What it does:
- Auto-detects framework, Vite config, entry point, CSS libraries
- Asks about auth middleware, third-party modules, API folder structure
- Generates `.agents/twd-patterns.md` with project-specific patterns
- Installs `twd-js` and `twd-cli`, writes a `test:ci` script and `twd.config.json`, with the project's own frontend dev script in `webServer`
- Adds `twd-lint`: as an ESLint plugin when the project has an ESLint flat config, otherwise as a `lint:twd` script
- Wires the `twd()` Vite plugin (or a dev-only `initTWD` block and a committed `mock-sw.js` for non-Vite projects), with the sidebar's search box and speed selector on
- Finds a `public/mock-sw.js` from an earlier setup, which the plugin no longer needs, and offers to remove it
- Runs the suite once to confirm the wiring

### `twd-ci-setup`

Sets up CI/CD for TWD tests — installs `twd-cli`, optionally configures code coverage, and generates a GitHub Actions workflow.

What it does:
- Detects your project setup (framework, Vite config, existing workflows)
- Installs `twd-cli` if `twd-setup` has not already
- Optionally sets up code coverage with `vite-plugin-istanbul` + `nyc` (requires Vite)
- Has `twd-cli` start the frontend from `webServer`, so no workflow has a step for it. No backend or `json-server` runs: the tests mock every request
- On Vite, sets production mode in CI, which roughly halves the run, unless the project has React Testing Library tests, which need React's development build. Coverage stays on there, and `vite build` stays uninstrumented
- Generates `.github/workflows/twd-tests.yml`, which lints the TWD tests before the browser run
- Optionally generates `.github/workflows/twd-record.yml` — label a PR `record` and get one video per test the branch added
- Wires the environment variables the app needs into **both** workflows — a recording has to start the same app the tests do

### `twd`

Autonomous testing agent that writes, runs, and fixes in-browser tests. The agent picks it up when you ask for testing work.

Examples:
- "Write tests for the login page"
- "Run all TWD tests and fix any failures"
- "Set up TWD and test the dashboard"

The agent follows a 5-phase workflow:
1. **Detect** — checks project state and reads `.agents/twd-patterns.md`
2. **Setup** — installs TWD if needed (packages, Vite plugin or entry point)
3. **Write** — analyzes your app and writes flow-based tests, plus Testing Library `render()` component tests when a component itself is the subject, then type-checks and lints them (`npx twd-lint --fix`) before the first browser run
4. **Run & Fix** — runs tests headlessly via twd-cli, which starts the app when it is not running, isolates failures with `--test`, fixes them, closes with a full-suite run
5. **Report** — summarizes coverage and results

## Tested Scenarios

The skills are checked with Claude Code's [plugin evals](https://code.claude.com/docs/en/plugin-evals): each scenario scaffolds a small project, runs the skill without a human in the loop, and grades the files it writes. A scenario listed here is one a skill change cannot quietly break.

| Scenario | Skill | Verified |
|---|---|---|
| Vite + React app with TanStack Query and ESLint | `twd-setup` | `twd()` Vite plugin serving the mock service worker with no file to install, search and speed selector on, `twd.config.json` starting the frontend and not the project's backend, `test:ci`, twd-lint in the ESLint config, query cache reset in `twd-patterns.md` |
| A project set up when `mock-sw.js` was copied into `public/` | `twd-setup` | `twd-js` updated first, then an offer to delete the file, with the `twd-js init` steps and the plugin that go with it. Nothing deleted without asking |
| Angular app | `twd-setup` | `mock-sw.js` installed and committed, `initTWD` behind a build-time `TWD_ENABLED` define, no Vite plugin |
| App with a json-server backend and a required env var | `twd-ci-setup` | Test workflow on the `twd-cli` action, a separate label-triggered recording workflow, both running the frontend only, isolated from the backend |
| React app with a Testing Library component test, coverage requested | `twd-ci-setup` | istanbul wired, `test:ci` with coverage on, `webServer` added with the dev command, a workflow out of production mode that reports coverage |
| Page flow tests | `twd` | Runner imports, mocks before visit, every async call awaited, payload asserted on the request, type-checked and linted |
| Repeated buttons, a portal dialog and a redirect | `twd` | `within` from `twd-js`, the dialog found with `screenDomGlobal`, the exact path checked after the redirect |
| Component test with Testing Library | `twd` | Rendered into an isolated host, cleaned up between tests, network mocked rather than project code stubbed |
| A page around a third-party component (camera scanner) | `twd` | The component replaced with `twd.mockComponent()`, its callbacks driven by the fake, the page's own code untouched |
| A failing suite to get green | `twd` | `webServer` added so twd-cli starts the app, a filtered `--test` run before the full one, `run.json` read, the test fixed rather than the app |
| Fixing a hand-written test | `twd` | twd-lint run and every report fixed |
| A unit-test request in a project with TWD | `twd` | The skill stays out of it: unit tests are left to the project's own runner |

Scenarios outside this table may still work; they are not guarded yet, and neither are other agents: the evals run in Claude Code. See [`evals/README.md`](evals/README.md) for the exact checks and how to run them.

## Packages Used

| Package | Purpose | Scope |
|---------|---------|-------|
| `twd-js` | Core testing library | devDependency |
| `twd-cli` | Headless test runner — the agent loop and CI | devDependency |
| `twd-lint` | Lints TWD tests: missing `await`, wrong runner imports, `rule.request.body`, `it.only` | devDependency (optional) |
| `vite-plugin-istanbul` | Code coverage instrumentation | devDependency (optional) |
| `nyc` | Coverage reporting (text, html, lcov) | devDependency (optional) |

All packages are published by [BRIKEV](https://www.npmjs.com/~brikev) under MIT license. TWD code is guarded by `import.meta.env.DEV` — never included in production builds. `twd-cli` operates exclusively on localhost.

## Project Config: `.agents/twd-patterns.md`

Generated by `twd-setup`, this file contains:
- Framework and Vite configuration
- Runner commands, app URL, dev command, default branch and type-check command
- Standard imports and beforeEach template
- Visit path prefixes
- API service folder location
- Auth middleware and permission mapping
- Third-party modules (what to Sinon-stub in tests)
- CSS/component library references

The `twd` agent reads this file at the start of every run to use project-specific values.

## Updating

**Claude Code** — refresh the marketplace, update the plugin, then restart Claude Code:

```bash
claude plugin marketplace update twd-ai
claude plugin update twd@twd-ai
```

**Other agents:**

```bash
npx skills update
```

## License

MIT
