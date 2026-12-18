---
name: "principle-information-hiding"
description: "Information Hiding — reveal as little as possible: a name is not exported unless a caller outside its module needs it, a module's exports are its whole public surface and every added export needs a reason because widening is cheap and retracting is not, the surface answers the questions callers ask instead of mirroring the representation, and nothing is exported only so a test can reach it. Load when adding an export, designing a module's or service's surface, or reviewing what a module reveals"
type: "principle"
scope: "global"
---

# Information Hiding (Reveal As Little As Possible)

## Rule

A module is defined by the design decision it **hides**. Its surface reveals as little as possible about how it
works, so the decision can change without any caller learning that it did.

Operationally, in TypeScript:

1. **Not exporting is the default.** A name without `export` is visible to its own file only. An exported
   name is a promise: it says that callers you have not read may depend on this name, this signature, and
   this behaviour. Write the declaration unexported and add `export` when a caller outside the module
   genuinely needs it.
2. **A module's exports are its surface.** Adding an export is the only widening that counts, and each one
   is a decision with a reason, not a convenience for one call site.
3. **The surface is the questions callers ask, not the representation.** Returning the internal array,
   map or record a module keeps publishes its representation however private the variable holding it is.
4. **A test does not widen the surface.** A name exported only so a test can reach it is a public name
   every other caller can reach too. Test through the surface, or move the logic into a module whose surface
   it belongs to.

## Examples

1. **Export the operation, not its helpers**
   A module that exports every helper it defines has no surface, only contents.

```ts
// ❌ Bad — every helper is exported because it might be useful. A screen started importing
// `toQueryString` to build its own URL, so when the client switched to sending filters in the
// request body, that screen kept sending the old query string and showed every issue unfiltered.
export const toQueryString = (filter: IssueFilter): string => new URLSearchParams(filter).toString()

export const issuesUrl = (baseUrl: string, filter: IssueFilter): string =>
  `${baseUrl}/issues?${toQueryString(filter)}`

export const listIssues = (http: HttpGet, baseUrl: string, filter: IssueFilter) =>
  http.get(issuesUrl(baseUrl, filter))
```

```ts
// ✅ Good — the module exports the one operation callers need. How the filter reaches the
// server is this module's decision and can change without any caller noticing.
const toQueryString = (filter: IssueFilter): string => new URLSearchParams(filter).toString()

export const listIssues = (
  http: HttpGet,
  baseUrl: string,
  filter: IssueFilter,
): Effect.Effect<ReadonlyArray<Issue>, RequestFailed> =>
  http.get(`${baseUrl}/issues?${toQueryString(filter)}`)
```

2. **Hide the decision, not just the data**
   A service whose surface mirrors its representation has hidden nothing, however private its state is.

```ts
// ❌ Bad — the state is private, but `entries` hands the array out. A screen sorted it in place
// to show the newest first, the queue then replayed writes newest first, and an edit made
// offline overwrote the comment it was meant to follow.
interface PendingWrites {
  readonly entries: () => Array<PendingWrite>
  readonly push: (write: PendingWrite) => Effect.Effect<void>
}
```

```ts
// ✅ Good — the surface is what callers ask: queue a write, how many are waiting, replay them.
// The order, the storage and the replay strategy stay one service's business.
interface PendingWrites {
  readonly enqueue: (write: PendingWrite) => Effect.Effect<void, StorageFailed>
  readonly count: Effect.Effect<number>
  readonly replay: Effect.Effect<void, ReplayFailed>
}
```

## Why It Matters

Parnas's argument has not aged: you decompose a system by what is **likely to change**, and each module hides
one of those decisions. A module that reveals its representation has published a decision instead of hiding
one, and every consumer becomes a reason not to revise it.

The spine of the rule is the asymmetry between widening and retracting. Widening costs one word: add
`export`. Retracting costs finding and rewriting every caller, and a caller that learned the representation
rather than the name — sorting the returned array, building its own URL — still compiles after the change
and breaks only at runtime. The type-checker catches a removed export; it does not catch a decision a caller
copied.

That is also why review is where this is enforced. An unnecessary `export` passes every check and looks in
the diff exactly like a necessary one. Nobody but a reviewer is going to catch it, so a reviewer has to be
looking.

## Pragmatism Caveat

The rule is about what a module **reveals**, not about ceremony. A record with no invariant — a decoded
response, the props of a component — has plain readonly fields, because no decision is being hidden and
accessors would add nothing but noise. Where an invariant does exist, the state stays inside the module and
the surface enforces it.

A type that is exported only because it types an exported function or field is part of the surface a caller
needs, and needs no note. When you deliberately export more than a caller strictly needs, say why in a
comment at the declaration. An undocumented export the module does not intend to support is
indistinguishable from an oversight, and will be depended on as though it were supported.

## Checklist

Before committing code, verify:

- [ ] Every new export has a caller outside its module that needs it
- [ ] No name is exported solely so a test can reach it
- [ ] A module's or service's surface is the questions callers ask, not a mirror of its representation
- [ ] No exported function returns a mutable reference to the module's internal state
- [ ] Plain readonly fields appear only on records with no invariant to protect
- [ ] Any deliberate over-exposure is explained in a comment at the declaration

## References

- [principle-single-responsibility](principle-single-responsibility.md) - Related: A module can only own one
  responsibility if callers cannot reach past its surface
- [principle-law-of-demeter](principle-law-of-demeter.md) - Related: A surface that reveals its internals is
  what makes reach-through possible

## External References

- [On the Criteria To Be Used in Decomposing Systems into Modules — D. L. Parnas](https://dl.acm.org/doi/10.1145/361598.361623)
