# Effect tests

How to test Effect logic with `@effect/vitest`. Every example is copied from a test that runs in `just test`;
the path under it names the file. An Effect test imports `describe`, `it` and `expect` from `@effect/vitest`,
which re-exports Vitest's and adds `it.effect`, `it.layer` and `it.live`.

## A plain effect

`it.effect` runs the `Effect` the test returns. Write the body with `Effect.gen` and `yield*` what it needs.

```ts
const countOpen = (statuses: ReadonlyArray<string>) =>
  Effect.succeed(statuses.filter((status) => status !== 'done').length);

describe('countOpen', () => {
  it.effect('counts only unfinished issues when statuses are mixed', () =>
    Effect.gen(function* () {
      //* Given
      const statuses = ['todo', 'done', 'in_progress'];

      //* When
      const open = yield* countOpen(statuses);

      //* Then
      expect(open).toBe(2);
    }),
  );
});
```

From `test/effect/plain.test.ts`.

## A typed failure

Run the effect with `Effect.exit` and assert with `assertExitFailure`, or with `Effect.result` and assert with
`assertFailure`; both come from `@effect/vitest/utils`. Compare against the expected error value, so the
assertion checks its tag and fields. Never match a message string.

```ts
class IssueNotFound extends Schema.TaggedError<IssueNotFound>()('IssueNotFound', {
  key: Schema.String,
}) {}

const findIssue = (key: string) =>
  key === 'SEL-1'
    ? Effect.succeed({ key, title: 'First' })
    : Effect.fail(new IssueNotFound({ key }));

describe('a typed failure', () => {
  it.effect('fails with the missing key, asserted on the exit', () =>
    Effect.gen(function* () {
      const exit = yield* Effect.exit(findIssue('SEL-404'));
      assertExitFailure(exit, Cause.fail(new IssueNotFound({ key: 'SEL-404' })));
    }),
  );

  it.effect('fails with the missing key, asserted on a result', () =>
    Effect.gen(function* () {
      const result = yield* Effect.result(findIssue('SEL-404'));
      assertFailure(result, new IssueNotFound({ key: 'SEL-404' }));
    }),
  );
});
```

From `test/effect/failure.test.ts`.

## Time

`it.effect` provides `TestClock`: time stands still until the test moves it with `TestClock.adjust` from
`effect/testing`. Fork the effect that waits, advance the clock past its schedule or timeout, then join the
fiber. This tests a timeout, a retry schedule or a debounce in milliseconds. Never sleep for real or read the
wall clock in a test.

```ts
// Fails twice, then succeeds; retried every second.
const flakyFetch = (attempts: Ref.Ref<number>) =>
  Ref.updateAndGet(attempts, (n) => n + 1).pipe(
    Effect.flatMap((n) => (n < 3 ? Effect.fail('unavailable' as const) : Effect.succeed('loaded'))),
    Effect.retry(Schedule.spaced('1 second')),
  );

describe('time', () => {
  it.effect('retries on a schedule without waiting for it', () =>
    Effect.gen(function* () {
      const attempts = yield* Ref.make(0);
      const fiber = yield* Effect.forkChild(flakyFetch(attempts));
      yield* TestClock.adjust('2 seconds');
      expect(yield* Fiber.join(fiber)).toBe('loaded');
      expect(yield* Ref.get(attempts)).toBe(3);
    }),
  );

  it.effect('times out a request that never answers', () =>
    Effect.gen(function* () {
      const fiber = yield* Effect.forkChild(Effect.never.pipe(Effect.timeoutOption('10 seconds')));
      yield* TestClock.adjust('10 seconds');
      expect(yield* Fiber.join(fiber)).toEqual(Option.none());
    }),
  );
});
```

From `test/effect/time.test.ts`.

## A dependency

Provide a stub of a service as a `Layer`. Share it across a file, or a `describe` block, with `it.layer`;
provide it to one test with `Effect.provide`. A service is always stubbed with a layer. Use `vi.mock` only for a
module that is not a service.

```ts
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
```

From `test/effect/dependency.test.ts`.

## An HTTP call

Provide `HttpClient.HttpClient` (from `effect/http`) built with `HttpClient.make`, which answers with a
prepared `Response`, as Effect's own HttpApiClient tests do. Cover a success, an error status and a body that
fails to decode.

```ts
const Issue = Schema.Struct({ key: Schema.String, title: Schema.String });

const getIssue = (key: string) =>
  Effect.gen(function* () {
    const client = (yield* HttpClient.HttpClient).pipe(HttpClient.filterStatusOk);
    const response = yield* client.get(`https://multica.test/api/issues/${key}`);
    return yield* HttpClientResponse.schemaBodyJson(Issue)(response);
  });

// Answers every request with the given response, as Effect's own HttpApiClient tests do.
const respondWith = (response: () => Response) =>
  Layer.succeed(
    HttpClient.HttpClient,
    HttpClient.make((request) => Effect.succeed(HttpClientResponse.fromWeb(request, response()))),
  );

describe('an HTTP call', () => {
  it.effect('decodes a successful response', () =>
    Effect.gen(function* () {
      const issue = yield* getIssue('SEL-1').pipe(
        Effect.provide(respondWith(() => Response.json({ key: 'SEL-1', title: 'First' }))),
      );
      expect(issue).toEqual({ key: 'SEL-1', title: 'First' });
    }),
  );

  it.effect('fails with the status on an error response', () =>
    Effect.gen(function* () {
      const error = yield* getIssue('SEL-1').pipe(
        Effect.provide(respondWith(() => new Response(null, { status: 404 }))),
        Effect.flip,
      );
      expect(error._tag).toBe('HttpClientError');
      expect(error).toMatchObject({
        reason: { _tag: 'StatusCodeError', response: { status: 404 } },
      });
    }),
  );

  it.effect('fails to decode a body of the wrong shape', () =>
    Effect.gen(function* () {
      const error = yield* getIssue('SEL-1').pipe(
        Effect.provide(respondWith(() => Response.json({ key: 'SEL-1' }))),
        Effect.flip,
      );
      expect(error._tag).toBe('SchemaError');
    }),
  );
});
```

From `test/effect/http.test.ts`.

## Real services

`it.live` runs with the real clock and other live services. Use it only when the test needs the real clock or
network, and say why in a comment on the test.

```ts
describe('real services', () => {
  // Live because it checks a timestamp against the wall clock; TestClock starts at the epoch.
  it.live('reads the real time', () =>
    Effect.gen(function* () {
      const now = yield* Clock.currentTimeMillis;
      expect(now).toBeGreaterThan(Date.parse('2026-01-01'));
    }),
  );
});
```

From `test/effect/live.test.ts`.
