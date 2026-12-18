# Screen tests

A screen test renders the real Expo Router routes from `src/app` with React Native Testing Library, in the
`mobile` Vitest project with `vitest-native`, acts through accessible controls and asserts what the user sees.
Run it with `just test-mobile <file>`.

Every example below is taken from [`test/mobile/home.test.tsx`][home] or [`test/mobile/inbox.test.tsx`][inbox],
which run in CI. The inbox route is a fixture used only by tests, in [`test/mobile/fixtures/`][fixtures].

## Rendering a route

Render through `renderApp` from [`test/mobile/render-app.tsx`][helper], never `renderRouter('./src/app')`.
The helper loads every route file through Vite, so `vi.mock` reaches what a route imports; a directory string
makes `renderRouter` load the routes with Node instead. Pass `initialUrl`, and `wrapper` for providers.
`renderApp` returns a promise: await it. Assert the pathname on its result.

```tsx
test('opening the root route displays the Selectrica home screen', async () => {
  const app = await renderApp({ initialUrl: '/' });
  expect(app.getPathname()).toBe('/');
  expect(await screen.findByText('selectrica')).toBeOnTheScreen();
});
```

From [`test/mobile/home.test.tsx`][home]. A route used only by tests goes in `routes`, keyed like a path under
`src/app`:

```tsx
const renderInbox = (unread: ReadonlyArray<string>) =>
  renderApp({
    initialUrl: '/fixtures/inbox',
    routes: { 'fixtures/inbox': InboxScreen },
    wrapper: withInbox(unread),
  });
```

From [`test/mobile/inbox.test.tsx`][inbox].

## Finding elements

Query `screen` by role and accessible name first, `getByRole('button', { name })`; by text second; by test id
last. A control that cannot be found by role is an accessibility defect: fix the screen, not the test. A button's
accessible name comes from its `aria-label` or, without one, from its text. Replace the fixture button's text
with an icon and give it no `aria-label`, and the query fails with
`Unable to find an element with role: button, name: Mark all read`.

```tsx
const markAllRead = screen.getByRole('button', { name: 'Mark all read' });
```

From [`test/mobile/inbox.test.tsx`][inbox].

## Acting and asserting state

Act with `userEvent` from `@testing-library/react-native`: `userEvent.press`, `userEvent.type`. Wait for what
appears afterwards with a `findBy*` query, never a fixed wait. Assert state with the library's matchers:
`toBeOnTheScreen`, `toHaveAccessibleName`, `toBeDisabled`, `toBeEnabled`, `toBeChecked`, `toBeExpanded`.
[`test/mobile/matchers.d.ts`][matchers] types them for Vitest.

```tsx
test('marking all read clears the count and disables the control', async () => {
  await renderInbox(['SEL-1', 'SEL-2']);
  expect(await screen.findByText('2 unread')).toBeOnTheScreen();
  const markAllRead = screen.getByRole('button', { name: 'Mark all read' });
  expect(markAllRead).toBeEnabled();

  await userEvent.press(markAllRead);

  expect(await screen.findByText('All read')).toBeOnTheScreen();
  expect(screen.getByRole('button', { name: 'Mark all read' })).toBeDisabled();
});
```

From [`test/mobile/inbox.test.tsx`][inbox].

## Data and dependencies

Replace what a screen depends on in this order. No screen test touches the network.

1. **A service:** provide a stub layer through `wrapper`, as an [Effect test](references/effect.md#a-dependency) does.
   `InboxProvider` stands in for however the app will provide services to screens, which is not decided yet;
   whatever that is, the test wraps the routes in it with a stub layer.

   ```tsx
   const inboxWith = (unread: ReadonlyArray<string>) =>
     Layer.succeed(Inbox, { unread: Effect.succeed(unread) });

   const withInbox =
     (unread: ReadonlyArray<string>) =>
     ({ children }: { readonly children: ReactNode }) => (
       <InboxProvider layer={inboxWith(unread)}>{children}</InboxProvider>
     );
   ```

2. **A module that is not a service:** `vi.mock`, at the top of the test file. Never `jest.mock`.

   ```tsx
   vi.mock('./fixtures/greeting', () => ({ greeting: () => 'Hello, tester' }));
   ```

Both from [`test/mobile/inbox.test.tsx`][inbox].

## What is mocked

`vitest-native` renders the real `react-native` for Android and replaces reanimated, worklets,
`react-native-safe-area-context` and `react-native-screens` by default; it prints the list when a run starts.
`expo-router/testing-library` calls `jest.mock` and `jest.useFakeTimers` itself, through the jest-compat layer in
`vitest.config.ts`.

## What this cannot prove

Layout, native modules, gestures and performance: the test renderer has no layout engine, no device and no
real timing. Prove device behaviour with `/android-test`, and launch or frame timing with `/android-profile`.

[home]: https://github.com/LNSD/selectrica/blob/main/test/mobile/home.test.tsx
[inbox]: https://github.com/LNSD/selectrica/blob/main/test/mobile/inbox.test.tsx
[fixtures]: https://github.com/LNSD/selectrica/tree/main/test/mobile/fixtures
[helper]: https://github.com/LNSD/selectrica/blob/main/test/mobile/render-app.tsx
[matchers]: https://github.com/LNSD/selectrica/blob/main/test/mobile/matchers.d.ts
