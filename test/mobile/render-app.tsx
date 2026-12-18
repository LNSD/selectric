/// <reference types="vite/client" />
import type { MemoryContext } from 'expo-router/build/testing-library/context-stubs';
import { renderRouter } from 'expo-router/testing-library';

type RenderAppOptions = Parameters<typeof renderRouter>[1] & {
  /** Extra routes used only by tests, keyed like `src/app` paths: `fixtures/inbox`. */
  readonly routes?: MemoryContext;
};

// Every file expo-router treats as a route (its ponyfill matches /\.[tj]sx?$/), loaded through Vite so
// `vi.mock` reaches the modules a route imports. `renderRouter('./src/app')` would load them with Node.
const modules = import.meta.glob<MemoryContext[string]>('../../src/app/**/*.{ts,tsx,js,jsx}', {
  eager: true,
});

const appRoutes: MemoryContext = Object.fromEntries(
  Object.entries(modules).map(([file, mod]) => [
    file.replace('../../src/app/', '').replace(/\.[tj]sx?$/, ''),
    mod,
  ]),
);

/** Renders the app's real routes, plus any test-only `routes`, as `renderRouter` does. */
export const renderApp = ({ routes, ...options }: RenderAppOptions = {}) =>
  renderRouter({ ...appRoutes, ...routes }, options);
