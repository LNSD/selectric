---
name: "tests-organization"
description: "Test placement and boundaries for logic, property tests, screen integration and Android journeys, including typed substitutes for external dependencies. Load when adding or moving a test, choosing a test environment or replacing a collaborator"
type: "arch"
scope: "global"
---

# Test Placement and Boundaries

**Place each test where it can observe the behavior it promises.** When a refresh fails,
use a logic test to check that the service retains the last successful result. Use a
screen test to check that the user can still read it and see that it is stale.

## Keep logic independent of the renderer

Put a module's logic tests beside the code in `src/` as `*.test.ts`. Put standalone
logic tests under `test/` with the same suffix. Both locations belong to the `logic`
Vitest project. Keep route rendering and native dependencies out of these tests.

Use a named example for a particular input and outcome. For an invariant, exercise the
same property over many generated inputs with `it.prop` or `it.effect.prop` from
`@effect/vitest`. Property tests belong in the same project as other logic tests.
For instance, a round trip over generated issues checks that encoding preserves their
data. A separate example with a missing key checks the rejection the generator for
valid issues cannot produce.

## Replace dependencies at the boundary

Exercise the real subject. Give it a typed substitute for the collaborator that would
otherwise need a server or device. Supply an Effect service through a `Layer` so a
change to the service contract reaches the test at type-check time.

Choose the substitute according to what must still run. To check a screen's response to
a failed refresh, supply a service that fails. To check how that service interprets an
HTTP response, supply an HTTP client that returns the response and let the real service
read it. Stubbing the service in the second case would supply the very result under test.

```ts
// ✅ Good — the layer supplies the limit, leaving the decision to the real operation.
import { describe, expect, it } from '@effect/vitest';
import { Context, Effect, Layer } from 'effect';

class RunLimit extends Context.Service<RunLimit, { readonly maximum: number }>()('RunLimit') {}

const canStartRun = (active: number) =>
  Effect.gen(function* () {
    const limit = yield* RunLimit;
    return active < limit.maximum;
  });

describe('canStartRun', () => {
  it.effect('refuses another run when all slots are occupied', () =>
    Effect.gen(function* () {
      //* Given
      const limit = Layer.succeed(RunLimit, { maximum: 2 });

      //* When
      const allowed = yield* canStartRun(2).pipe(Effect.provide(limit));

      //* Then
      expect(allowed).toBe(false);
    }),
  );
});
```

## Distinguish a rendered screen from an installed app

Put screen integration tests in `test/mobile/` as `*.test.tsx` for the `mobile` Vitest
project. Render the real routes and providers, act through accessible controls and
assert what appears on screen. Import test APIs from `vitest`. The router's Jest
compatibility layer is internal to the renderer. Keep `jest.*` out of test code.

Use an Android journey under `test/android/` when the behavior depends on the installed
app, native services or actual connectivity. A screen test can show the retry control
after a simulated connection failure. Only a device journey can establish what happens
when the phone loses its connection.

## Checklist

- [ ] The file location and suffix select the intended test environment.
- [ ] Examples cover concrete cases and generated inputs exercise a stated invariant.
- [ ] The subject runs for real, and the substitute leaves the behavior under test intact.
- [ ] Screen tests exercise visible behavior and device claims have device coverage.

## References

- [tests-functions](tests-functions.md) - Foundation: Isolating fixtures and controlling time within a case
- [principle-information-hiding](principle-information-hiding.md) - Foundation: Testing through the public surface
