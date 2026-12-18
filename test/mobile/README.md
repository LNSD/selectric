# Screen integration tests

These tests render the real Expo Router routes and layout from `src/app` with React Native Testing Library,
in the `mobile` Vitest project with `vitest-native`, act through accessible controls, and assert what the user sees. They run in a test
renderer, not on a device. `vitest-native` renders the real `react-native` for Android and mocks
reanimated, worklets, `react-native-safe-area-context` and `react-native-screens`. Its jest-compat layer is
there because `expo-router/testing-library` calls `jest.mock` and `jest.useFakeTimers` itself; a test imports
from `vitest` and never calls `jest.*`.

Run them through the `/code-test` skill: `just test-mobile`, or `just test-mobile <file>` for one screen.

## Current coverage

- [Home](home.test.tsx): the root route shows the `selectrica` title.
