# Screen integration tests

These tests render the real Expo Router routes and layout from `src/app` with jest-expo and React Native
Testing Library, act through accessible controls, and assert what the user sees. They run in a test
renderer, not on a device.

Run them through the `/code-test` skill: `just test-mobile`, or `just test-mobile <file>` for one screen.

## Current coverage

- [Home](home.test.tsx): the root route shows the `selectrica` title.
