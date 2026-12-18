import { describe, expect, it } from '@effect/vitest';
import { Effect } from 'effect';

// A smoke test: the test runner and Effect are wired up.
describe('effect', () => {
  it.effect('runs an effect', () =>
    Effect.gen(function* () {
      const answer = yield* Effect.succeed(42);
      expect(answer).toBe(42);
    }),
  );
});
