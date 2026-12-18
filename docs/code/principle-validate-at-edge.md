---
name: "principle-validate-at-edge"
description: "Validate at the Edge (hard shell, soft core) — every value from outside the app, a response from the Multica API, data read back from the phone's storage, a deep link or a route parameter, is typed unknown until a Schema decodes it, once, at the boundary, into a type the rest of the code trusts; the invariant lives in the Schema, a constraint between fields is a check on one composite Schema, domain functions take the decoded type and never re-check it, malformed input becomes a tagged error at the edge instead of a crash deeper in, conversions such as a timestamp string to a date happen once in the Schema, and checks that need other state stay in the domain. Load when calling the API, reading or writing stored data, handling a deep link or route parameter, declaring a Schema, or reading any value from outside the process"
type: "principle"
scope: "global"
---

# Validate at the Edge (Hard Shell, Soft Core)

## Rule

Every value that enters from outside, whether a response from the Multica API, data read back from the phone's
storage, a deep link, or a route parameter, arrives untrusted and typed wider than reality. Decode it **once**,
at the boundary, with a `Schema`, into a type the rest of the code can trust. Past that point, no function
re-checks. The boundary is the hard shell; the domain is the soft core. Concretely:

- An invariant is established in the `Schema` that decodes the value, with a check or a brand, not in a
  standalone guard and not in a screen. That is the one place the invariant lives, and every entry point
  decodes through it.
- A constraint between two fields is an invariant of the pair, so the pair is one `Schema` with one check, and
  the code past the edge takes the pair as one type. It is never a comparison in the one function that needed it.
- The API client decodes every response before returning it, and the storage service decodes every value it
  reads back. Data stored by an older build of the app is as untrusted as a response from the server.
- Domain functions and screens take the decoded types, never the raw payload or a raw `string` id.
- Untrusted input is typed as what it is until it is decoded: `unknown`. An interface or an `as` that asserts a
  shape nobody checked is a trusted type on untrusted data.
- Malformed input becomes a tagged error at the edge, in the Effect's error channel: a rejected response, a
  stored value that is discarded, a route that shows "not found". Never an `undefined` read three calls down.
- Conversions happen once, inside the `Schema`: an ISO timestamp string to a date, a cursor string to a page
  token, a nullable field to an `Option`.

## Examples

1. **Decode into domain types at the boundary; the domain trusts them**
   A route parameter is a string. Everything past the route receives meaning.

```ts
// ❌ Bad — the domain function takes a raw string and validates it itself. Every other caller
// must remember to do the same, and the deep link handler did not: an id with a trailing slash
// reached the API, and the screen showed a generic network error for a link that was just wrong.
const loadIssue = (id: string) =>
  Effect.gen(function* () {
    if (!/^[0-9a-f-]{36}$/.test(id)) {
      return yield* new InvalidIssueId({ id });
    }
    const api = yield* MulticaApi;
    return yield* api.issue(id);
  });
```

```ts
// ✅ Good — the invariant lives in the Schema; the route decodes; the domain trusts.
// The deep link handler decodes through the same Schema, so both entry points agree.
const IssueId = Schema.String.check(Schema.isPattern(/^[0-9a-f-]{36}$/)).pipe(Schema.brand("IssueId"));
type IssueId = typeof IssueId.Type;

// Boundary
const issueRoute = (param: unknown) =>
  Schema.decodeUnknownEffect(IssueId)(param).pipe(
    Effect.mapError((cause) => new IssueNotFound({ cause })),
    Effect.flatMap(loadIssue),
  );

// Domain — no defensive checks; the type carries the proof
const loadIssue = (id: IssueId) =>
  Effect.gen(function* () {
    const api = yield* MulticaApi;
    return yield* api.issue(id);
  });
```

2. **Cross-field constraints belong to a composite type**
   A relationship between two fields is an invariant of the pair, so the pair is the type.

```ts
// ❌ Bad — each date decodes on its own, and the one function that needed the order checks it.
// The activity export did not: a shared link with the dates swapped asked the API for an inverted
// range, and the user got an empty file with no reason given.
const activityRoute = (params: { from: unknown; to: unknown }) =>
  Effect.gen(function* () {
    const from = yield* Schema.decodeUnknownEffect(Schema.DateFromString)(params.from);
    const to = yield* Schema.decodeUnknownEffect(Schema.DateFromString)(params.to);
    if (from.getTime() > to.getTime()) {
      return yield* new InvalidActivityLink({ reason: "range" });
    }
    return yield* loadActivity(from, to);
  });
```

```ts
// ✅ Good — the range is one type and the order is its invariant, checked where it is decoded.
// Every function that takes a DateRange, the export included, holds a range that is in order.
const DateRange = Schema.Struct({ from: Schema.DateFromString, to: Schema.DateFromString })
  .check(
    Schema.makeFilter(({ from, to }) => from.getTime() <= to.getTime(), {
      expected: "a range whose `from` is not after its `to`",
    }),
  )
  .pipe(Schema.brand("DateRange"));
type DateRange = typeof DateRange.Type;

const activityRoute = (params: unknown) =>
  Schema.decodeUnknownEffect(DateRange)(params).pipe(
    Effect.mapError((cause) => new InvalidActivityLink({ cause })),
    Effect.flatMap(loadActivity),
  );
```

3. **A response is decoded by the client, once**
   A response checked wherever it is consumed is a response that is eventually consumed somewhere new.

```ts
// ❌ Bad — a type argument asserts the shape nobody checked, and each screen re-checks what it uses.
// The list screen added last did not: the server sent `null` for an unassigned issue, and
// `issue.assignee.name` crashed the render.
const listIssues = (http: Http) => http.getJson<ReadonlyArray<Issue>>("/api/issues");
```

```ts
// ✅ Good — the client is the boundary. A response that does not match fails there, with a
// tagged error the screen reports, before any screen reads a field; `null` became an Option.
const Issue = Schema.Struct({
  id: IssueId,
  title: Schema.String,
  assignee: Schema.OptionFromNullOr(Member),
  updatedAt: Schema.DateFromString,
});

const listIssues = (http: Http) =>
  http.getJson("/api/issues").pipe(
    Effect.flatMap(Schema.decodeUnknownEffect(Schema.Array(Issue))),
    Effect.mapError((cause) => new UnexpectedResponse({ path: "/api/issues", cause })),
  );
```

4. **Stored data degrades; it does not take the app down**
   What the phone kept may have been written by an older build, or cut short when the app was killed.

```ts
// ❌ Bad — the parsed value is trusted to have the shape the current build writes. After an
// update renamed a field, every user's first launch crashed on the cached inbox.
const loadCachedInbox = (store: KeyValueStore) =>
  Effect.map(store.read("inbox"), (raw) => JSON.parse(raw ?? "[]").items);
```

```ts
// ✅ Good — decoding is fallible at the edge. A stored value that no longer decodes is a
// tagged error the caller turns into "nothing cached", and the app fetches afresh.
const CachedInbox = Schema.fromJsonString(Schema.Struct({ items: Schema.Array(InboxItem) }));

const loadCachedInbox = (store: KeyValueStore) =>
  store.read("inbox").pipe(
    Effect.flatMap(Schema.decodeUnknownEffect(CachedInbox)),
    Effect.mapError((cause) => new StoredValueError({ key: "inbox", cause })),
  );
```

## Why It Matters

The app reads responses from a server that may run a different version than the one it was built against, and
data that an earlier build of itself wrote to the phone. Either can hold a value the types do not describe: a
`null` where an object was promised, a renamed field, a truncated write. Trusted where they land, the failure
surfaces somewhere else entirely, as a crash in a screen far from the request that caused it, with nothing tying
the two together and nothing the user can act on.

A single narrow point also localizes the fix. When the API gains a field, the one `Schema` is what changes, and a
malformed response is one clear error rather than a broken screen. Because the invariant lives in the `Schema`,
every entry point that reaches the same domain, the screen, the deep link, a test building a value by hand,
enforces it identically. Scattered per-screen checks buy the opposite: several partial contracts, and the union
of them is nobody's job.

## Pragmatism Caveat

The signal for where a check belongs is what it depends on:

- **Depends only on the incoming value → the edge**: shape, required fields, formats, ranges, and constraints
  between fields of one response or one stored value.
- **Depends on other state → the domain**: "is this workspace signed in?", "is this issue still in the
  cache?", "has the user already sent this comment?". These need the rest of the app, and the edge does not have
  it.

Do not push state-dependent checks into the boundary, and do not let shape checks leak past it. Do not
re-validate in the soft core: a function taking a decoded type does not check its fields again, and a value its
type already excludes is never checked at run time. A deliberate re-check covers only what a type cannot express,
with a comment at that spot saying why; any other re-validation is dead code that hides where the real contract
lives. An undocumented re-check is always wrong.

## Checklist

Before committing code, verify:

- [ ] Every response from the Multica API is decoded with a `Schema` in the client, before it is returned
- [ ] Every value read back from the phone's storage is decoded with a `Schema` by the code that reads it
- [ ] Every invariant is a check or brand in a `Schema`, not a guard in a screen or a standalone helper
- [ ] A constraint between fields is a check on one composite `Schema`, not a comparison in a function that
      needed it
- [ ] Route parameters and deep links are decoded into domain types; domain functions never take the raw input
- [ ] Undecoded input is typed `unknown`; no `as` or unchecked interface stands in for decoding
- [ ] Malformed input fails with a tagged error at the edge, never an `undefined` read further in
- [ ] Downstream functions contain zero re-validation of what the boundary guaranteed
- [ ] Conversions such as timestamp strings to dates happen once, inside the `Schema`
- [ ] Checks that need other state stay in the domain

## References

- [principle-least-surprise](principle-least-surprise.md) - Related: A decode that can fail returns an `Effect`;
  its return type tells the truth

## External References

- [Parse, Don't Validate](https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/)
- [Using Types To Guarantee Domain Invariants](https://lpalmieri.com/posts/2020-12-11-zero-to-production-6-domain-modelling/)
- [Architecture Patterns with Python (O'Reilly)](https://www.oreilly.com/library/view/architecture-patterns-with/9781492052197/)
- [Effect Schema documentation](https://effect.website/docs/schema/introduction/)
