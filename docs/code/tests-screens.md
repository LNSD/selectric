---
name: "tests-screens"
description: "Screen integration tests: rendering routes through the shared render helper, test-only routes, querying by role and accessible name, acting with userEvent, state matchers and a stub layer through wrapper. Load when writing or reviewing a screen test, rendering an Expo Router route in a test or querying a rendered screen"
type: "core"
scope: "global"
---

# Screen Tests

**MANDATORY for ALL screen integration tests in the project**

A screen test renders the app's real routes, acts through the controls a user can reach and asserts what the
user sees. Where it lives and what only a device proves are in `tests-organization`.

## Render the routes through the shared helper

Render through the shared render helper in `test/mobile/`, and pass the initial URL the test starts from. The
helper loads every route through Vite, so a module mock reaches what a route imports. Never pass a directory
string to `renderRouter`: it loads the routes with Node, and a mock the test declares never reaches them.

```tsx
vi.mock('./fixtures/clock', () => ({ now: () => new Date('2026-01-01T09:00:00Z') }));

// ✅ Good — the routes load through Vite, and the mocked clock reaches the agents screen.
await renderApp({ initialUrl: '/agents' });

// ❌ Bad — the routes load with Node; the screen reads the real clock and the test passes only by the hour.
renderRouter('./src/app', { initialUrl: '/agents' });
```

A route used only by tests is passed to the helper with the test's routes, keyed like a path under `src/app`.
It is never placed under `src/app`, where it would ship in the app.

```tsx
// ✅ Good — the fixture route exists only in the test.
await renderApp({ initialUrl: '/fixtures/runs', routes: { 'fixtures/runs': RunListFixture } });
```

## Query by role and accessible name

Query by role and accessible name first, by text second, by test id last. A role query finds a control the
way a screen reader does, so it fails when a user relying on one could not find it. A control that cannot be
found by role is an accessibility defect: fix the screen, give it a role and a name, not the test.

```tsx
// ✅ Good — fails if the button loses its accessible name.
const retry = screen.getByRole('button', { name: 'Retry' });

// ❌ Bad — passes for an icon with no label, which a screen reader announces as "button".
const retry = screen.getByTestId('retry-button');
```

## Act with userEvent and assert state with the matchers

Act with `userEvent`: `userEvent.press`, `userEvent.type`. It goes through the same press and focus events a
user produces, so a disabled or covered control does not respond. Assert state with the React Native Testing
Library matchers, such as `toBeOnTheScreen`, `toBeDisabled` and `toHaveAccessibleName`, not by reading props.
How to wait for what appears afterwards is in [tests-functions](tests-functions.md).

```tsx
// ✅ Good — presses as a user does, then checks the state the user sees.
await userEvent.press(screen.getByRole('button', { name: 'Cancel run' }));
expect(await screen.findByText('Run cancelled')).toBeOnTheScreen();
expect(screen.getByRole('button', { name: 'Cancel run' })).toBeDisabled();

// ❌ Bad — calls the handler directly and reads a prop, so a disabled button still "works".
screen.getByRole('button', { name: 'Cancel run' }).props.onPress();
expect(screen.getByRole('button', { name: 'Cancel run' }).props.disabled).toBe(true);
```

## Supply services through wrapper

A screen that needs a service gets a stub layer through the helper's `wrapper` option, which wraps the
rendered routes in the providers. How a service is replaced is in `tests-organization`.
No screen test touches the network: every service a screen reaches is a stub.

```tsx
// ✅ Good — the screen reads runs from a stub layer, with no server.
const runsWith = (runs: ReadonlyArray<Run>) => Layer.succeed(Runs, { list: Effect.succeed(runs) });

const withRuns =
  (runs: ReadonlyArray<Run>) =>
  ({ children }: { readonly children: ReactNode }) => (
    <RunsProvider layer={runsWith(runs)}>{children}</RunsProvider>
  );

await renderApp({ initialUrl: '/runs', wrapper: withRuns([queuedRun]) });
```

## Checklist

- [ ] The test renders through the shared render helper with an initial URL, never `renderRouter` with a directory.
- [ ] A test-only route is passed to the helper and is not under `src/app`.
- [ ] Elements are queried by role and accessible name, then text, then test id; a control with no role is fixed in the screen.
- [ ] The test acts with `userEvent` and asserts state with the testing library's matchers.
- [ ] A service reaches the screen as a stub layer through the helper's `wrapper` option.
- [ ] No screen test touches the network.

## References

- [tests-functions](tests-functions.md) - Related: Awaiting the outcome instead of a fixed wait
