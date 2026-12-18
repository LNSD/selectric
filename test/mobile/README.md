# Screen integration tests

These tests render the real Expo Router routes from `src/app` through [`render-app.tsx`](render-app.tsx), in the
`mobile` Vitest project with `vitest-native`. How to write one, and what it cannot prove: the `/code-test`
skill's [screen tests reference](../../.agents/skills/code-test/references/screen.md).

Run them through the `/code-test` skill: `just test-mobile`, or `just test-mobile <file>` for one screen.

## Current coverage

- [Home](home.test.tsx): the root route shows the `selectrica` title.
- [Inbox fixture](inbox.test.tsx): a test-only route showing a stub service, a press and a `vi.mock`.
