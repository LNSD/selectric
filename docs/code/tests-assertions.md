---
name: "tests-assertions"
description: "Vitest matchers for whole values, sequences and individual facts, useful failure diagnostics and typed Effect failures. Load when writing or reviewing test assertions, checking an error or choosing what a test should compare"
type: "core"
scope: "global"
---

# Test Assertions

**A failure should show what the caller expected and what it received.** Give the matcher
the value that would help someone diagnose the failure. A boolean comparison inside
`expect` usually throws that value away.

## Compare the value the caller relies on

Use `toBe` for a primitive or for object identity. Use `toEqual` for a complete record or
sequence. A whole record is one fact when the caller relies on all its fields. For example,
compare a decoded task with the original after a round trip. Generated records can have
a null prototype, so a prototype check with `toStrictEqual` can reject a correct round trip.

When the promise is narrower, compare just what it covers. Use `toMatchObject` for the
relevant fields of a larger object. If ordering is the promise, project the keys in order and
compare the sequence in one assertion. A membership check would miss a swap.

## Make each failure explain one fact

Give independent facts separate assertions. Check a collection's length before indexing
it when the length matters. A missing row should produce a count mismatch instead of
a property access error. Avoid joining checks with `&&` or packing unrelated fields into
an array for a single comparison.

Use a matcher that prints the mismatch directly. For a count, prefer
`expect(rows).toHaveLength(2)` over `expect(rows.length === 2).toBe(true)`.
Add context to the assertion when the title and diff leave the reader guessing which
input failed. Keep the actual value available to Vitest for its diff.

## Check the failure and its data

For a typed Effect failure, capture `Effect.result` and use `assertFailure` from
`@effect/vitest/utils` with the expected error. When the cause itself matters, use
`Effect.exit` and `assertExitFailure` with the expected cause. A test that checks only
that the operation failed also passes when it fails for the wrong reason.

```ts
// ✅ Good — the assertion checks both the lock and the workspace it applies to.
import { describe, it } from '@effect/vitest';
import { assertFailure } from '@effect/vitest/utils';
import { Effect, Schema } from 'effect';

class WorkspaceLocked extends Schema.TaggedError<WorkspaceLocked>()('WorkspaceLocked', {
  id: Schema.String,
}) {}

const openWorkspace = (id: string, lockedIds: readonly string[]) =>
  lockedIds.includes(id) ? Effect.fail(new WorkspaceLocked({ id })) : Effect.succeed(id);

describe('openWorkspace', () => {
  it.effect('reports the requested workspace when it is locked', () =>
    Effect.gen(function* () {
      //* Given
      const lockedIds = ['west', 'east'];

      //* When
      const result = yield* Effect.result(openWorkspace('east', lockedIds));

      //* Then
      assertFailure(result, new WorkspaceLocked({ id: 'east' }));
    }),
  );
});
```

Check the error tag and relevant fields when a dependency supplies additional details.
Leave rendered diagnostic text out of the comparison. For a rejected payload, follow
[the Schema issue path rule](ts-effect-schema-decode.md#6-test-the-accept-case-the-reject-case-and-the-path).
When the promise is what the user reads, assert the visible message in a screen test.

## Checklist

- [ ] The matcher exposes the actual value and checks exactly the promised fields or sequence.
- [ ] Each assertion checks one fact, and the failure identifies the input when needed.
- [ ] A failure for the wrong reason or with the wrong data fails the test.

## References

- [tests-functions](tests-functions.md) - Related: The behavior promised by the title and checked in Then
- [ts-effect-schema-decode](ts-effect-schema-decode.md) - Related: Checking where a payload failed to decode
