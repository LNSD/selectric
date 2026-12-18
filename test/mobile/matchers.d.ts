import type { JestNativeMatchers } from '@testing-library/react-native/dist/matchers/types';

// React Native Testing Library registers its matchers on `expect`, but types them for Jest only.
declare module 'vitest' {
  interface Matchers<T = unknown> extends JestNativeMatchers<void> {}
}
