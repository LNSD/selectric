import { describe, expect, it } from '@effect/vitest';
import { Context, Effect, Layer } from 'effect';

class Inbox extends Context.Service<
  Inbox,
  { readonly unread: Effect.Effect<ReadonlyArray<string>> }
>()('Inbox') {}

const badge = Effect.gen(function* () {
  const inbox = yield* Inbox;
  const unread = yield* inbox.unread;
  return unread.length > 9 ? '9+' : String(unread.length);
});

const inboxWith = (unread: ReadonlyArray<string>) =>
  Layer.succeed(Inbox, { unread: Effect.succeed(unread) });

describe('a dependency', () => {
  it.layer(inboxWith(['SEL-1', 'SEL-2']))('with a stub inbox shared by the file', (it) => {
    it.effect('shows the unread count', () =>
      Effect.gen(function* () {
        expect(yield* badge).toBe('2');
      }),
    );
  });

  it.effect('caps the count, with a stub provided to one test', () =>
    Effect.gen(function* () {
      const many = Array.from({ length: 12 }, (_, i) => `SEL-${i}`);
      expect(yield* badge.pipe(Effect.provide(inboxWith(many)))).toBe('9+');
    }),
  );
});
