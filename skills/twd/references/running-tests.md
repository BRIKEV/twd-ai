# TWD Test Running Reference

<!-- Network scope: twd-cli launches a local headless Chrome (Puppeteer) against the local dev server, which it can start.
     No external network connections. Dev-only dependency (--save-dev). -->

twd-cli launches its own headless browser and starts the app too: no server to
bring up, no tab, no focus, nothing for the user to watch.

## The dev server

`twd.config.json` says where the app is and how to start it:

```json
{
  "url": "http://localhost:5173",
  "webServer": { "command": "npm run dev" }
}
```

- **`url` answers** — that server is used and left running (`Using the server
  already running at …`), so a user working in `npm run dev` is not disturbed.
- **Nothing answers** — `command` is started, and stopped when the run ends.

So run twd-cli directly. Do not start a server in the background, probe the URL
or ask the user to start anything. If `webServer` is missing, add it: the dev
command from `twd-patterns.md`, otherwise the `package.json` script that starts
the frontend (`dev`, or `start`). An existing `webServer` stays as it is.

No backend is needed, not even a `json-server`: the tests mock every request. A
test that fails because a real API is down is missing a mock. Add the mock, do
not start the API.

A server that cannot start makes the run `interrupted` before any test, and
`error.diagnostic` has the last lines of its output. Fix the command or the
`url` when that is the cause; report anything else, such as a broken build or a
missing environment variable. Whether TWD is active is not a question for the
user either: if it is not, twd-cli says so and names the fix (see
*Diagnostics*).

## Cadence

```bash
# First run after writing a file — the describe name runs the whole file
npx twd-cli run --test "Todo list"

# Isolating a failure (repeatable, OR'd)
npx twd-cli run --test "should create a todo" --test "should show the error"

# Everything this branch added or changed
npx twd-cli run --changed-since origin/<default>

# Closing run — unfiltered
npx twd-cli run
```

`<default>` is the default branch from `twd-patterns.md`, or
`git symbolic-ref --short refs/remotes/origin/HEAD` (strip `origin/`), falling
back to `main`. If `--changed-since` fails for any git reason — no remote, ref
not in the clone, not a git repository — skip the branch check and say so in
the report.

The closing run always happens unless `twd-patterns.md` says `Closing run: CI`.
Never pass a filtered or `--changed-since` run off as the full suite.

A `--test` filter that matches nothing exits 1 with `No tests matched
filter(s): …` — grep the test files for the exact describe or it title.
`npx twd-cli run --help` lists every flag.

## Reading the result

Every run, filtered or not, writes a report folder and ends its console output
with a pointer to it:

```
  Report: .twd/report/index.html
```

```
.twd/report/
  run.json       # the result, machine-readable — read this
  summary.md     # only what broke, sized for a PR comment
  index.html     # for a human: failures, recordings, layout snapshot diffs
  recordings/    # clips, when --record is set
  snapshots/     # layout snapshot captures, when one failed
```

The folder is `report.dir` from `twd.config.json` when that is set. With
`"report": false` there is no folder; read the console block instead (below).

**Read `run.json` with the Read tool after every run.** It is the whole answer —
never pipe the console through `tee`, `head` or `tail`, never grep for `✓`,
never count lines.

```json
{
  "outcome": "failed",
  "summary": {
    "passed": 41, "failed": 1, "skipped": 0, "notRun": 0, "stoppedEarly": false,
    "contracts": { "passed": 12, "errors": 0, "warnings": 1, "skipped": 0 }
  },
  "error": null,
  "tests": [
    {
      "path": "Todo list > should create a todo",
      "status": "fail",
      "attempts": 3,
      "error": "AssertionError: expected 3 rows to have length 4 (at http://localhost:5173/todos)",
      "diagnostics": { "mockRules": { "registered": 3, "triggered": 2, "untriggered": ["createTodo"] } }
    },
    { "path": "Todo list > should filter completed", "status": "pass", "attempts": 2 }
  ]
}
```

- **`outcome`** — `passed`, `failed` or `interrupted`. It always agrees with
  the exit code; start here.
- **`interrupted`** — the run never finished: server unreachable, sidebar
  missing, a `--test` filter that matched nothing, a crash. `error.message`
  says what happened and `error.diagnostic`, when it is not `null`, names the
  fix; look the message up under *Diagnostics*. `tests` holds whatever
  finished before it stopped. A `--changed-since` run with no changed tests is
  not interrupted: it is `passed` with zero tests.
- **`status: "fail"`** — a failure. `path` is the describe-path to pass to
  `--test`, `error` is the assertion, and `diagnostics.mockRules` is the
  `mock rules` row (see below).
- **`status: "pass"` with `attempts` > 1** — a retry, and each one is a
  finding. If you wrote or touched the test, fix it like a failure: usually a
  missing `await twd.waitFor(...)`, state not reset in `beforeEach`, or a mock
  registered after `visit`. Otherwise list it in the report with its attempt
  number. A green run with retries is not a clean run.
- **`summary.contracts`** — contract validation, not test failures.
  `warnings` never fail a run. `errors` come from a spec in `mode: "error"` and
  make the outcome `failed` even when every test passed; the failing mocks are
  in `contracts.results[]` with `validation.valid: false`.
- **`summary.stoppedEarly`** — the run stopped at the failure limit, and
  `notRun` tests never ran. Fix the listed failures before looking for more.
- `handlers` lists the whole suite's describe tree; skip it.

The console block says the same thing in brief, and it is what to read when the
report is disabled:

```
--- Run complete ---
  Passed: 41 | Failed: 1 | Skipped: 0
  Duration: 38.2s

  Failed tests (1):
    × Todo list > should create a todo
      mock rules  2/3 triggered — createTodo never requested
      AssertionError: expected 3 rows to have length 4

  Retried (1):
    ✓ Todo list > should filter completed (passed on attempt 2)

  Report: .twd/report/index.html
```

### One report per run

Each run replaces the folder, so after the fix loop it holds the last filtered
run, not the suite. Read it right after the run that wrote it. To keep a run's
report while running others — the closing run while you re-check a fix, say —
give it its own folder:

```bash
npx twd-cli run --report-dir .twd/closing
```

`npx twd-cli report <dir> --format markdown` prints a saved report's
`summary.md`; `--format json` prints its `run.json`.

`.twd/` is generated output and belongs in `.gitignore`; setup adds it. If
`.gitignore` does not list `.twd` or `.twd/`, add it (see `setup.md`).

## The `mock rules` diagnostic

A failing test that registered mock rules gets a row above its error:

```
    mock rules  6/7 triggered — catalog never requested
```

Of 7 registered rules, 6 were requested by the app and `catalog` never was. A
rule that never fires usually means its URL or method does not match what the
app requests — a faster lead than the assertion, because it names the mock.
With several misses it expands, capped at five. The row is absent when the test
registered no rules.

**Do not trust that row on a full-suite run.** It reads the global rule
registry, which nothing resets between tests unless the project clears it, so
rules from earlier tests are counted and blamed on this one.

1. Re-run the one test alone with `npx twd-cli run --test "the failing test"`.
   In isolation the row is accurate.
2. If the aliases change or disappear, it was bleed. Debug the assertion.
3. The durable fix is in the test setup. `afterEach` comes from `twd-js/runner`
   and must sit inside a `describe()`:

   ```ts
   import { describe, it, afterEach } from "twd-js/runner";
   import { twd } from "twd-js";

   describe("Inquiries", () => {
     afterEach(() => {
       twd.clearRequestMockRules();
     });
     // ...
   });
   ```

### The worker rows

Two more rows can appear there, and `run.json` has them as
`diagnostics.serviceWorker` and `diagnostics.mockRules.uncontrolled`. Both mean
that the rule never reached the service worker, so do not look for the cause in
the mock's URL or in the app.

A fresh browser has no worker yet, and a first test that mocks straight away can
run before it takes control. Wait for it once, in the `beforeEach` of that test:

```ts
beforeEach(async () => {
  await twd.waitFor(() => expect(navigator.serviceWorker.controller).to.exist);
  twd.clearRequestMockRules();
});
```

If the wait times out, the worker is not being served at all: see the
`no service worker controlling the page` row under *Diagnostics*.

## Seeing a test

```bash
npx twd-cli run --record --test "<exact it() title>"
```

Writes one clip per matched test to `.twd/report/recordings/`, listed in
`run.json` under `recordings` and playable from `index.html`. Needs ffmpeg on the PATH;
twd-cli checks the binary before launching anything and says what is missing.
This is how a human reviews what you built. Offer it in the report; do not run
it unasked.

## Diagnostics

| Output | Likely cause | Fix |
|---|---|---|
| `Could not reach <url> (ERR_CONNECTION_REFUSED)` | No `webServer` in `twd.config.json` | Add it (see *The dev server*) |
| `"<command>" exited with code N before <url> answered` | The script does not exist, the build is broken, or the command goes to the background | Read the server output under the message. The command has to keep running |
| `<url> did not answer within 60000ms of starting "<command>"` | The server came up on another port, or it is slow | Match `url` to the port in the output. If it is only slow, raise `webServer.timeout` |
| `Page loaded but the TWD sidebar (#twd-sidebar-root) did not appear` | `twd()` plugin missing from the Vite config, or gated behind an env flag the dev command did not set | Check `vite.config.*` and `webServer.command`. After `Using the server already running`, another app may be on that port |
| `No tests matched filter(s)` | Typo in `--test`, or the file is not discovered | Grep the test files for the exact title. For a new `.tsx` file check `testFilePattern` |
| `A single chunk of tests exceeded Puppeteer's protocolTimeout` | One hanging test | Isolate with `--test`; look for an un-awaited promise or an element that never appears |
| A failing test takes ~12 s | twd-js retries a failing assertion until its timeout, then reports it | Read the error. A value that will never change on retry is a wrong expectation, not a timing problem |
| `--changed-since <ref>: <ref> is not in this clone` | No remote, shallow clone, base branch not fetched, or any other git error | Skip the branch check locally; in CI set `fetch-depth: 0` |
| `Unable to find role X` | Element missing or has a different role | Check the component markup; use the correct role/name |
| `Unable to find an element with the text` | Text differs or has not rendered yet | Use a regex (`/text/i`) or `findByText` for async content |
| `Expected X to equal Y` | Mock data does not match the expected shape | Update the mock data or the expected value |
| `Timed out waiting for element` | Async element queried with `getBy` | Use `await screenDom.findByRole(...)` |
| `Rule "alias" was not executed` | Mock URL or method does not match the real request, or `waitForRequest` ran before/after it fired | `twd.getRequestCounts()`: 0 means the mock never matched, > 0 means a timing problem. Verify the string URL (boundary-aware). Hardcode dynamic IDs. `urlRegex: true` only as a last resort |
| `Cannot read property of null` | Missing `await` | Add `await` before `twd.get()`, `userEvent.*`, etc. |
| `twd.mockRequest is not a function` | TWD did not initialize | Check `twd()` is in the Vite config, or the `initTWD` block in the entry file runs |
| `worker  no service worker controlling the page` | The worker was not served | `twd()` plugin: update it with `npm install --save-dev twd-js@latest`, and check `serviceWorker` is not `false`. Without the plugin: `npx twd-js init <public folder>`. If only the first test of a run has it, see the next row |
| `<alias> was registered before the service worker controlled the page` | The first test mocked before the worker of a fresh browser was ready | Wait for it first: see *The worker rows* |
| Assertion fails intermittently, or shows under `Retried` | Render not finished when asserted | Wrap the check in `await twd.waitFor(() => ...)`. Not preemptively — only for a test that failed on timing. See `test-api.md` "waitFor vs twd.wait" |
| `mock rules 0/N triggered` on a test that registers no mocks | Rule bleed from earlier tests | See *The `mock rules` diagnostic* |
