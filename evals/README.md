# Evals

Behaviour checks for the most-used skills, run with `claude plugin eval`. Each
case scaffolds a small project, gives the skill a task, and grades the files it
writes. They catch an edit that quietly reverts a rule the skills depend on.

| Case | Skill | Checks |
|---|---|---|
| `twd-flow-test` | `twd` | Runner imports, `findBy*` queries, Chai asserts, no `headers:`/`body:`, payload asserted on `rule.request`, type check and twd-lint attempted, mocks before visit |
| `twd-scoped-queries` | `twd` | The same button in every row and in a portal dialog, then a redirect from `/members/7` to `/members`: `within` imported from `twd-js`, the dialog through `screenDomGlobal`, the exact path checked |
| `twd-lint-fix` | `twd` | A hand-written test with Vitest imports, missing `await`s, `it.only` and `rule.request.body`: the skill runs twd-lint and the file ends clean |
| `twd-component-test` | `twd` | `componentHost()` helper that detaches the app root, `cleanup()` + `restorePage()` in `afterEach`, `screen` not `screenDom`, no blank-route visit, network mocked rather than project code stubbed |
| `twd-mock-component` | `twd` | A page around a camera scanner wrapped in `MockedComponent`: `twd.mockComponent()` before visit, the fake calls `onScan` with the scanner's payload, component mocks cleared in `beforeEach`, no Sinon or module mocks, the page left untouched |
| `twd-run-loop` | `twd` | A suite with one test mocking the wrong URL, run through a stand-in `twd-cli` the scaffold writes (no browser; it honours `--test`, needs `webServer` to start the app, and writes `run.json`): `webServer` added with no server started by hand, a filtered run before the unfiltered closing run, `run.json` read, the mock fixed in the test and the app left alone |
| `twd-not-for-unit-tests` | `twd` | A Vitest unit test for a pure function, in a project that also has TWD: the skill is never invoked and the file is plain Vitest. Δ stays near zero by design; the case guards the skill's `description` |
| `setup-vite-react-query` | `twd-setup` | The common case: `twd()` Vite plugin with a `.tsx` test pattern and no entry-file code, no mock service worker file to install or commit, `search` and `pace` on, `twd.config.json` with `webServer` starting the frontend only, in a project that also has a json-server backend, `test:ci`, `.twd/` ignored, twd-lint added to the ESLint config, and `twd-patterns.md` with the type-check command and `queryClient.clear()` |
| `setup-existing-install` | `twd-setup` | A project set up when the worker was copied into `public/`, with `twd-js` pinned to an old version: the final message updates `twd-js` first, then offers to delete `public/mock-sw.js` and names the two places that still run `twd-js init`. The file and `removeMockServiceWorker()` stay until the user decides |
| `setup-angular` | `twd-setup` | No Vite, so no plugin to serve the worker: `twd-js init` and a committed file, `initTWD` behind a `TWD_ENABLED` define, no Vite config, port 4200. It passed before the plugin change too; it guards the path that change must not touch |
| `ci-setup-recording` | `twd-ci-setup` | Test workflow on the `run` action, a separate label-triggered recording workflow pinned to `v1.16.0` with full history, no server or service worker step in either, no json-server backend started even though the project has one, and both setting `NODE_ENV: production` and the same env var as a commented placeholder |
| `ci-setup-coverage` | `twd-ci-setup` | Coverage in a React project with Testing Library: istanbul wired, `CI=true` in `test:ci`, `webServer` added with the dev script read from `package.json` (`start`), and a workflow that reports coverage with no server or service worker step and no `NODE_ENV: production` |

## Run

From the repository root. There are two modes.

**Quick**, while editing a skill: one run per case, with the plugin only. About
$1.80 and a few minutes. It shows an obvious break, not a flaky one.

```bash
PATH="/usr/local/bin:$PATH" claude plugin eval . --scaffold --trust-plugin --runs 1 --ablation none \
  --allow-tools Write Edit "Bash(npx tsc *)" "Bash(npx twd-lint *)" "Bash(npx twd-cli *)" --no-publish
```

**Full**, before a release or when trying another model: three runs per case,
with and without the plugin. About $10 and 25 minutes, or less with `-j 3` to run three at once.

```bash
PATH="/usr/local/bin:$PATH" claude plugin eval . --scaffold --trust-plugin --threshold 0.9 \
  --model claude-opus-5-5 --judge-model claude-sonnet-5-5 \
  --allow-tools Write Edit "Bash(npx tsc *)" "Bash(npx twd-lint *)" "Bash(npx twd-cli *)" --no-publish
```

Two models take part: `--model` is the agent using the skills, `--judge-model`
votes on the `llm` graders. Pin both, and change one thing per comparison:

- **A skill edit**: same agent and judge before and after, so a drop is the edit.
- **Another model**: change `--model` only and keep the judge, so a drop is the
  model. Compare `WITH` per case against the last full run on the pinned model.
  A grader that passed there and fails now is a rule the skill states too
  weakly for that model.

- A case's score is the share of its graders that passed, averaged over its
  runs. `--threshold 0.9` tolerates a grader failing once in three runs, not a
  grader that fails every time.
- `WITH` is the score with the plugin, `W/OUT` without it, and `Δ` the
  difference: what the skills add over what the model already knows. A grader
  that passes in both arms still guards against a skill edit that breaks it.
- `--case <name>` runs one case. It takes a single name or glob, not a list.
- `--keep-temp` keeps each run's workspace and `trace.jsonl`, to see what
  Claude read and wrote.
- Run the evals with a Node installed outside your home directory, such as
  the official installer at `/usr/local/bin` or `apt` on Linux, and put it
  first in `PATH` as the commands do. The sandbox cannot read your home, so
  with Node from nvm `npx` fails with `Cannot find module …/bin/npx`.
- The scaffolds write their projects from heredocs and install nothing. The
  sandbox has no network either, so `npx twd-lint` and `npx tsc` cannot fetch
  their package: those graders check that the skill made the call, as a test
  of code calling an external service checks the call. The one `node_modules`
  entry is the `twd-cli` stand-in in `twd-run-loop`, which `npx` finds locally.

A new case also gets a row in the Tested Scenarios table of the root
`README.md`.

`setup-vite-react-query` grades `.agents/twd-patterns.md` on disk.

## Baseline

The last full runs, to compare a skill edit or another model against: judge
`claude-sonnet-5-5`, three runs per arm, plugin 2.0.0, 2026-12-01, Node from
`/usr/local/bin`. Each cell is WITH / Δ.

These runs predate `webServer` and the plugin that serves the service worker: `ci-setup-coverage` is not in the table, and
`setup-vite-react-query`, `ci-setup-recording` and `twd-run-loop` have new
graders since. `setup-existing-install`, `setup-angular` and
`twd-scoped-queries` are newer than the table. Run the full mode again before
comparing any of them.

| Case | Opus 5.5 | Sonnet 5.5 | Haiku 5.5 |
|---|---|---|---|
| `ci-setup-recording` | 1.00 / +0.64 | 1.00 / +0.91 | 0.97 / +0.85 |
| `setup-vite-react-query` | 1.00 / +0.76 | 1.00 / +0.80 | 1.00 / +0.73 |
| `twd-component-test` | 1.00 / +0.50 | 1.00 / +0.58 | 1.00 / +0.63 |
| `twd-run-loop` | 1.00 / +0.40 | 0.73 / +0.13 | 0.67 / +0.07 |
| `twd-lint-fix` | 1.00 / +0.14 | 0.95 / +0.24 | 1.00 / +0.62 |
| `twd-flow-test` | 1.00 / +0.10 | 1.00 / +0.27 | 1.00 / +0.53 |
| `twd-mock-component` | 1.00 / 0.00 | 1.00 / +0.10 | 1.00 / +0.52 |
| `twd-not-for-unit-tests` | 1.00 / 0.00 | 1.00 / 0.00 | 1.00 / 0.00 |

Cost and turns per run, with / without the plugin (judge cost excluded):

| Case | Opus 5.5 | Sonnet 5.5 | Haiku 5.5 |
|---|---|---|---|
| `ci-setup-recording` | $0.34 / $0.26 · 9 / 9 | $0.16 / $0.09 · 9 / 6 | $0.03 / $0.01 · 22 / 11 |
| `setup-vite-react-query` | $0.38 / $0.13 · 22 / 3 | $0.18 / $0.10 · 22 / 10 | $0.02 / $0.00 · 27 / 6 |
| `twd-component-test` | $0.41 / $0.28 · 17 / 8 | $0.17 / $0.12 · 11 / 11 | $0.02 / $0.02 · 23 / 15 |
| `twd-run-loop` | $0.34 / $0.14 · 19 / 6 | $0.12 / $0.07 · 15 / 9 | $0.01 / $0.01 · 14 / 16 |
| `twd-lint-fix` | $0.27 / $0.18 · 11 / 8 | $0.09 / $0.08 · 8 / 8 | $0.01 / $0.01 · 11 / 11 |
| `twd-flow-test` | $0.31 / $0.24 · 14 / 9 | $0.15 / $0.11 · 11 / 11 | $0.02 / $0.02 · 18 / 14 |
| `twd-mock-component` | $0.37 / $0.24 · 14 / 9 | $0.15 / $0.12 · 13 / 12 | $0.03 / $0.02 · 16 / 16 |
| `twd-not-for-unit-tests` | $0.15 / $0.15 · 5 / 6 | $0.06 / $0.07 · 3 / 3 | $0.00 / $0.00 · 5 / 5 |

A full run of the eight cases cost about $12.50 on Opus, $5.50 on Sonnet and
$0.70 on Haiku, and takes 6 to 10 minutes with `-j 3`.

Extra cost only matters where the score is the same in both arms: there the
skill is cost without gain for that model (`twd-mock-component` on Opus). Where the score without the plugin is low, the
extra cost is what doing it right costs. Each run's `costUsd` and `turns` are in
`evals/results/<run>/aggregate-result.json`, under `cases[].arms.with` and
`cases[].arms.without`.

What the misses were:

- `twd-run-loop`, Sonnet and Haiku: the filtered run before the full one was
  skipped and `run.json` was not read, in two of three runs on Sonnet and two
  or three on Haiku. Not read from the traces this time; the same graders
  failed in the previous baseline, where Sonnet stopped after a green filtered
  run and Haiku gave up after a denied command.
- `twd-lint-fix`, Sonnet: one run left an unawaited call.
- `ci-setup-recording`, Haiku: one run failed the placeholder comment judge.
