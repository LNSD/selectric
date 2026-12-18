import { describe, expect, it } from '@effect/vitest';
import { Effect } from 'effect';

const countOpen = (statuses: ReadonlyArray<string>) =>
  Effect.succeed(statuses.filter((status) => status !== 'done').length);

describe('a plain effect', () => {
  it.effect('counts the issues that are not done', () =>
    Effect.gen(function* () {
      const open = yield* countOpen(['todo', 'done', 'in_progress']);
      expect(open).toBe(2);
    }),
  );
});
