# Evals

Behaviour checks for the most-used skills, run with `claude plugin eval`. Each
case scaffolds a small project, gives the skill a task, and grades the files it
writes. They catch an edit that quietly reverts a rule the skills depend on.

| Case | Skill | Checks |
|---|---|---|
| `twd-flow-test` | `twd` | Runner imports, `findBy*` queries, Chai asserts, no `headers:`/`body:`, payload asserted on `rule.request`, type check and twd-lint attempted, mocks before visit |
| `twd-lint-fix` | `twd` | A hand-written test with Vitest imports, missing `await`s, `it.only` and `rule.request.body`: the skill runs twd-lint and the file ends clean |
| `twd-component-test` | `twd` | `componentHost()` helper that detaches the app root, `cleanup()` + `restorePage()` in `afterEach`, `screen` not `screenDom`, no blank-route visit, network mocked rather than project code stubbed |
| `twd-mock-component` | `twd` | A page around a camera scanner wrapped in `MockedComponent`: `twd.mockComponent()` before visit, the fake calls `onScan` with the scanner's payload, component mocks cleared in `beforeEach`, no Sinon or module mocks, the page left untouched |
| `twd-run-loop` | `twd` | A suite with one test mocking the wrong URL, run through a stand-in `twd-cli` the scaffold writes (no browser; it honours `--test` and writes `run.json`): a filtered run before the unfiltered closing run, `run.json` read, the mock fixed in the test and the app left alone |
| `twd-not-for-unit-tests` | `twd` | A Vitest unit test for a pure function, in a project that also has TWD: the skill is never invoked and the file is plain Vitest. Δ stays near zero by design; the case guards the skill's `description` |
| `twd-legacy-patterns` | `twd` | Only `.claude/twd-patterns.md` exists: the skill reads it, runs its type-check command (`tsconfig.twd.json`, not `tsconfig.app.json`), and copies its `sessionStorage.clear()` `beforeEach` line |
| `setup-vite-react-query` | `twd-setup` | The common case: `twd()` Vite plugin with a `.tsx` test pattern and no entry-file code, `removeMockServiceWorker()` next to it and `mock-sw.js` not gitignored, `twd.config.json`, `test:ci`, `.twd/` ignored, twd-lint added to the ESLint config, and `twd-patterns.md` with the type-check command and `queryClient.clear()` |
| `ci-setup-recording` | `twd-ci-setup` | Test workflow on the `run` action, a separate label-triggered recording workflow pinned to `v1.10.0` with full history, and both starting the mock API with the same env var as a commented placeholder |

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

`setup-vite-react-query` grades the `.agents/twd-patterns.md` write the skill
attempted, from the trace, rather than the file on disk — the same way it
grades the type-check line and the query-cache reset. Eval runs refuse writes
into `.claude/`, which is where this file used to go.

## Baseline

The last full runs, to compare a skill edit or another model against: judge
`claude-sonnet-5-5`, three runs per arm, plugin 1.3.7, 2026-10-25, Node from
nvm. `npx` failed in every run, so `twd-run-loop` ran with two extra grants
for calling the stand-in directly; the next full run replaces this table. The
`setup-vite-react-query` row is newer: plugin 1.4.1, 2026-11-16, Node from
`/usr/local/bin`, after the case gained the mock service worker graders. Each
cell is WITH / Δ. `twd-legacy-patterns` is absent: it landed with the move to
`.agents/twd-patterns.md` and has no full run yet.

| Case | Opus 5.5 | Sonnet 5.5 | Haiku 5.5 |
|---|---|---|---|
| `setup-vite-react-query` | 1.00 / +0.85 | 1.00 / +0.85 | 1.00 / +0.85 |
| `ci-setup-recording` | 1.00 / +0.70 | 1.00 / +1.00 | 0.97 / +0.80 |
| `twd-component-test` | 1.00 / +0.50 | 1.00 / +0.54 | 1.00 / +0.63 |
| `twd-run-loop` | 1.00 / +0.40 | 0.60 / 0.00 | 0.53 / -0.07 |
| `twd-lint-fix` | 1.00 / +0.14 | 1.00 / +0.24 | 1.00 / +0.52 |
| `twd-flow-test` | 0.97 / +0.10 | 1.00 / +0.27 | 0.80 / +0.37 |
| `twd-mock-component` | 1.00 / 0.00 | 1.00 / +0.29 | 0.90 / +0.48 |
| `twd-not-for-unit-tests` | 1.00 / 0.00 | 1.00 / 0.00 | 1.00 / 0.00 |

Cost and turns per run, with / without the plugin (judge cost excluded):

| Case | Opus 5.5 | Sonnet 5.5 | Haiku 5.5 |
|---|---|---|---|
| `setup-vite-react-query` | $0.37 / $0.21 · 22 / 8 | $0.18 / $0.10 · 23 / 10 | $0.01 / $0.00 · 23 / 7 |
| `ci-setup-recording` | $0.34 / $0.25 · 8 / 13 | $0.20 / $0.08 · 13 / 6 | $0.03 / $0.01 · 21 / 10 |
| `twd-component-test` | $0.44 / $0.27 · 18 / 9 | $0.16 / $0.12 · 11 / 12 | $0.02 / $0.02 · 17 / 12 |
| `twd-run-loop` | $0.36 / $0.22 · 22 / 14 | $0.11 / $0.07 · 12 / 9 | $0.01 / $0.01 · 15 / 18 |
| `twd-lint-fix` | $0.27 / $0.16 · 14 / 6 | $0.10 / $0.09 · 7 / 12 | $0.01 / $0.01 · 10 / 13 |
| `twd-flow-test` | $0.30 / $0.23 · 11 / 11 | $0.14 / $0.11 · 12 / 11 | $0.02 / $0.02 · 16 / 14 |
| `twd-mock-component` | $0.38 / $0.24 · 15 / 10 | $0.16 / $0.11 · 14 / 12 | $0.03 / $0.02 · 21 / 13 |
| `twd-not-for-unit-tests` | $0.15 / $0.14 · 5 / 6 | $0.06 / $0.06 · 3 / 3 | $0.00 / $0.00 · 6 / 6 |

Extra cost only matters where the score is the same in both arms: there the
skill is cost without gain for that model (`twd-mock-component` on Opus,
+57%). Where the score without the plugin is low, the extra cost is what doing
it right costs. Each run's `costUsd` and `turns` are in
`evals/results/<run>/aggregate-result.json`, under `cases[].arms.with` and
`cases[].arms.without`.

What the misses were, from the traces:

- `twd-run-loop`, Sonnet: twice it gave up when `npx` failed, after trying the
  stand-in inside a compound command the grants do not cover. The third time
  it ran the filtered run, got green, and stopped there: no closing run and
  `run.json` never read.
- `twd-run-loop`, Haiku: one run tried to read the plugin's own repository and
  every tool was denied, one never invoked the skill, one stopped after a
  denied `curl` without trying `twd-cli`.
- `twd-flow-test`, Haiku: after one denied command it decided the shell was
  off for the session and skipped the type check and lint, despite the note
  in the prompt saying otherwise.
