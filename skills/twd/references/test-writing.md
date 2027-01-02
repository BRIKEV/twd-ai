# TWD Test Writing Reference

TWD tests run inside the app's own dev server: the real app and component tree, with every external dependency (network, third-party providers, viewport) mocked or controlled by the test. TWD is **complementary to Playwright/Cypress**, not a replacement — never write Playwright-style tests with it. Tests run headlessly with `twd-cli` (see `running-tests.md`).

This file is the core: enough for most tests. Read **`test-api.md`** when you need more — URL matching beyond a plain path, regex URLs, waiting on the same request twice, `twd.waitFor`, Sinon module stubbing, uncommon interactions (`setInputValue`, `upload`, `hover`) or assertions (`be.focused`, `have.pathname`…), one test over a table of cases (`it.each`), or when a failure points at how an API was used.

### Imports

```typescript
import { twd, userEvent, screenDom, expect } from "twd-js";
import { describe, it, beforeEach, afterEach } from "twd-js/runner";
```

### File Rules

- Location: `src/twd-tests/` (organize by domain for larger projects)
- Naming: `*.twd.test.ts` (or `*.twd.test.tsx` if using JSX in mocks or Testing Library `render()`).
  The `twd()` plugin's default `testFilePattern` is `'/**/*.twd.test.ts'`, which matches `.ts` ONLY —
  a `.tsx` file needs `twd({ testFilePattern: '/**/*.twd.test.{ts,tsx}' })` or it is skipped silently
- One top-level `describe()` per file, by convention — nested `describe()` for sub-scenarios

### Element Selection Priority

**Query variant, in this priority order.** UI in a real app renders asynchronously (after navigation, fetches, state updates, a click), so every element query waits — not just the first one in a test:

1. `await screenDom.findBy*(...)` — waits for the element to appear. **Every query.** `findAllBy*` for lists. It checks the DOM straight away and resolves on that first check when the element is already there, so it costs nothing over `getBy*`
2. `screenDom.queryBy*(...)` — returns `null`. **Only** to assert that something is absent
3. `screenDom.getBy*(...)` — **only** inside a `twd.waitFor(() => ...)` callback, which needs a query that throws. As a step in the test it fails whenever the element is not there yet
4. `await twd.get(selector)` / `await twd.getAll(selector)` — CSS selector, **last resort**, when no Testing Library query can reach the element

**Find into a variable, then act and assert on it** — not `twd.should(await screenDom.findBy...(...), ...)` on one line. The variable stays valid across actions while the element stays mounted, because the framework updates the same DOM node:

```typescript
const counter = await screenDom.findByRole("button", { name: "Count is 0" });
await userEvent.click(counter);
twd.should(counter, "have.text", "Count is 1");
```

`twd.should` checks once and does not retry. Query again, with the expected state in the query, when the change arrives later than the action (after a fetch or a timer) or the element is replaced (conditional render, a changed `key`, a route change):

```typescript
await userEvent.click(save);
const saved = await screenDom.findByText("Saved");
twd.should(saved, "be.visible");
```

**Query type — by what the user perceives:**

1. `ByRole("button", { name: "Submit" })` — by ARIA role (preferred)
2. `ByLabelText("Email")` — form inputs by label
3. `ByText("Success!")` — by visible text
4. `ByTestId("user-card")` — by test ID (last Testing Library option; after it, only `twd.get`)

For portals/modals: use `screenDomGlobal` instead of `screenDom`.

For a button repeated in every row, or in the page and its dialog: `within(row)`, imported from `twd-js` — `await within(row).findByRole("button", { name: "Revoke" })`.

### Standard `mockRequest` Pattern

```typescript
// Always mock BEFORE twd.visit()
await twd.mockRequest("labelName", {
  method: "GET",
  url: "/api/endpoint",
  response: { data: "value" },
  status: 200,
});
await twd.visit("/page");
await twd.waitForRequest("labelName");
```

- `url` is boundary-aware string matching: `/api/users` matches `/api/users?page=1` but not `/api/users/123` or `/api/users-x`. Prefer string URLs; hardcode dynamic IDs (`/api/users/456`). `urlRegex: true` only as a last resort — see `test-api.md`.
- `await twd.waitForRequest("alias")` returns the rule; **`rule.request` is the parsed body** — `expect(rule.request).to.deep.equal({...})`, never `rule.request.body`.
- Response headers go in `responseHeaders` (`headers` is silently ignored). `status: 0` simulates a network failure.
- The service worker intercepts cross-origin requests too — mock third-party URLs the same way.
- When `waitForRequest` times out: `twd.getRequestCounts()` — `0` for the alias means the URL or method never matched.

### Assertions — Chai Style

`expect` from `twd-js` is **Chai**, so Jest matchers (`toBe`, `toEqual`) do not exist on it:

```typescript
expect(array).to.have.length(3);
expect(value).to.equal("expected");
expect(obj).to.deep.equal({ key: "value" });
expect(flag).to.be.true;
```

### Standard `beforeEach`

```typescript
beforeEach(() => {
  twd.clearRequestMockRules();
  twd.clearComponentMocks();
  // Reset app state if needed — see "State Isolation" below
});
```

### Standard Template

```typescript
import { twd, userEvent, screenDom, expect } from "twd-js";
import { describe, it, beforeEach } from "twd-js/runner";

const mockData = [
  { id: 1, name: "Item One" },
  { id: 2, name: "Item Two" },
];

describe("Feature Page", () => {
  beforeEach(() => {
    twd.clearRequestMockRules();
    twd.clearComponentMocks();
    // Reset app state if needed — see "State Isolation" below
  });

  it("should load and display items", async () => {
    await twd.mockRequest("getItems", {
      method: "GET",
      url: "/api/items",
      response: mockData,
      status: 200,
    });

    await twd.visit("/items");
    await twd.waitForRequest("getItems");

    const heading = await screenDom.findByRole("heading", { name: "Items" });
    twd.should(heading, "be.visible");
    const items = await screenDom.findAllByRole("listitem");
    expect(items).to.have.length(2);
  });

  it("should show empty state", async () => {
    await twd.mockRequest("getItems", {
      method: "GET",
      url: "/api/items",
      response: [],
      status: 200,
    });

    await twd.visit("/items");
    await twd.waitForRequest("getItems");

    const empty = await screenDom.findByText(/no items found/i);
    twd.should(empty, "be.visible");
  });
});
```

### Async/Await (Required)

```typescript
// All async — await each one
await twd.visit("/page");
await twd.get("button");
await twd.getAll(".item");
await userEvent.click(button);
await userEvent.type(input, "text");
await screenDom.findByRole("button");
await twd.mockRequest("alias", { method, url, response, status });
await twd.waitForRequest("label");
await twd.waitFor(() => expect(el).to.have.attribute("disabled"));
await twd.notExists(".spinner");
```

### State Isolation

`twd.visit()` is an SPA navigation (History API), not a page reload — a reload would destroy the test runner, which lives in the same page. So in-memory app state **persists between tests** unless `beforeEach` resets it:

| State | Reset in `beforeEach` |
|---|---|
| Stores (Zustand, Redux, Jotai, Pinia) | The store's reset method |
| Query caches (TanStack Query, SWR, Apollo, RTK Query) | The cache singleton's clear — see `.agents/twd-patterns.md` |
| localStorage / sessionStorage | `localStorage.clear()` |
| Module singletons | Re-assign to the initial value |

Visiting the current path again does remount the screen, also when only the query string or hash changes. To test a navigation that keeps the screen mounted, click the link instead of calling `visit` again.

Listeners and timers the app registers globally are removed in `afterEach`.

### Component Mocking and Module Stubbing

- Replacing a third-party component (payment SDK, map, video player): `test-advanced.md` — `MockedComponent`, `twd.mockComponent()` **before** `twd.visit()`, `twd.clearComponentMocks()` in `beforeEach`.
- Stubbing a hook or module (`useAuth0`, feature flags): `test-api.md` "Module Stubbing with Sinon". Sinon is its own package (`import Sinon from "sinon"`, never `twd-js/sinon`), and only default-export objects can be stubbed.

### What the checks catch, and what they do not

Before the first run, the self-check runs two checks on the files you wrote:

- **The type check** (TypeScript only) catches `body:` instead of `response:`, positional `mockRequest` arguments, `headers:` and Jest matchers. In a JavaScript project, check those by eye.
- **`npx twd-lint --fix`** catches a missing `await`, runner imports from Jest/Vitest/Mocha, `rule.request.body` and a leftover `it.only` (isolate with `npx twd-cli run --test "name"` instead).

Neither catches these:

1. `mockRequest` or `mockComponent` registered after `twd.visit()`
2. Node APIs (`fs`, `path`) — tests run in the browser
3. App state not reset in `beforeEach` (see State Isolation)
4. A regex URL where a string would match
