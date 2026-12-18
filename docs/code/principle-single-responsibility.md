---
name: "principle-single-responsibility"
description: "Single Responsibility — one module or service, one reason to change; split it when it touches several external systems, when its functions partition into groups over disjoint state, or when it mixes effects with pure computation, and extract the pure part. Load when designing services or modules, splitting a module, or reviewing a unit that both performs I/O and transforms data"
type: "principle"
scope: "global"
---

# Single Responsibility Principle (SRP)

## Rule

A module or service owns one responsibility. Split when any of these observable signals is present:

1. **Multiple external systems**: the functions touch several distinct outside worlds (the network, the
   phone's storage, the clock, the navigation stack). Each boundary is its own concern. Three is a strong
   signal; two warrants a split when they change independently.
2. **Disjoint state access**: the functions partition into groups that touch non-overlapping sets of state.
   The groups are separate services sharing a constructor by coincidence.
3. **Mixed effects and transformation**: the same unit both performs effects (send a request, read storage)
   and does pure computation (decoding, grouping, formatting). Extract the pure part — it is the part worth
   unit testing, and effects make that harder.

When a signal fires, split into focused units and compose them.

## Examples

1. **One concern per service**
   An inbox feature needs the server's inbox, a copy kept on the phone, and the unread count shown on a tab.

```ts
// ❌ Bad — one service owns the HTTP calls, the storage, and the badge count. Signals 1 and 2 both
// fire: it touches the network and the phone's storage, and `fetch`/`markRead` never touch the state
// that `save`/`load` do. A change to the storage format redeploys the request code with it.
interface InboxService {
  readonly fetch: () => Effect.Effect<ReadonlyArray<InboxItem>, RequestFailed>
  readonly markRead: (id: InboxItemId) => Effect.Effect<void, RequestFailed>
  readonly save: (items: ReadonlyArray<InboxItem>) => Effect.Effect<void, StorageFailed>
  readonly load: () => Effect.Effect<ReadonlyArray<InboxItem>, StorageFailed>
  readonly unreadCount: (items: ReadonlyArray<InboxItem>) => number
}
```

```ts
// ✅ Good — each unit is describable in one sentence, and the caller composes them.

// "talk to the server's inbox"
interface InboxApi {
  readonly fetch: () => Effect.Effect<ReadonlyArray<InboxItem>, RequestFailed>
  readonly markRead: (id: InboxItemId) => Effect.Effect<void, RequestFailed>
}

// "keep the last inbox on the phone"
interface InboxStore {
  readonly save: (items: ReadonlyArray<InboxItem>) => Effect.Effect<void, StorageFailed>
  readonly load: () => Effect.Effect<ReadonlyArray<InboxItem>, StorageFailed>
}

// "count what the badge shows" — pure, so not a service at all
const unreadCount = (items: ReadonlyArray<InboxItem>): number => items.filter((item) => !item.read).length
```

2. **Separate the pure transformation from the effect**
   Showing a comment thread splits in two: one function fetches, another is a pure grouping function. Only
   the pure one holds the tricky invariant (a reply whose parent is missing becomes a root, and a reply to a
   reply stays in its thread; neither is dropped), and only the pure one can be tested with a literal.

```ts
// ❌ Bad — the grouping rule is trapped inside the request. Testing "an orphaned reply is still
// shown" now needs a stubbed server, and the first version of this skipped every reply whose
// parent was not on the page — replies to a comment on the previous page silently disappeared.
const loadThread = (api: CommentsApi, issue: IssueId) =>
  Effect.gen(function* () {
    const comments = yield* api.list(issue)
    const roots = comments.filter((comment) => comment.parentId === null)
    return roots.map((root) => ({
      root,
      replies: comments.filter((comment) => comment.parentId === root.id),
    }))
  })
```

```ts
// ✅ Good — the effect is a thin shell over a pure core.

// pure: array in, threads out — tested with an array literal, no server
const groupThreads = (comments: ReadonlyArray<Comment>): ReadonlyArray<Thread> => {
  const byId = new Map(comments.map((comment) => [comment.id, comment]))
  // a reply to a reply belongs to the thread of its top-most ancestor on the page
  const rootOf = (comment: Comment): Comment => {
    const parent = comment.parentId === null ? undefined : byId.get(comment.parentId)
    return parent === undefined ? comment : rootOf(parent)
  }
  return comments
    .filter((comment) => rootOf(comment) === comment)
    .map((root) => ({
      root,
      replies: comments.filter((comment) => comment !== root && rootOf(comment) === root),
    }))
}

const loadThread = (api: CommentsApi, issue: IssueId): Effect.Effect<ReadonlyArray<Thread>, RequestFailed> =>
  api.list(issue).pipe(Effect.map(groupThreads))
```

## Why It Matters

A unit with one responsibility has one reason to change. A storage layer changing its format cannot break the
inbox request, because it does not contain any. An API gaining an endpoint cannot break the badge count.

The testability consequence is concrete: anything fused to an effect can only be exercised by stubbing a
server or the phone's storage — so the cases that are awkward to set up end up untested, and the ones that
are set up are slow enough to skip in the edit loop. Separable pure logic is tested with a literal and an
assertion, in milliseconds, at the point of the change.

## Pragmatism Caveat

Small units that touch two systems are not automatically wrong. A service that writes an issue to the
server and records the pending write on the phone is one concern when the point of the service is the
coupling between them (an action taken offline is never lost) — splitting them would put the invariant in
neither half.

When a signal fires and you keep the concerns together, say why in a comment at the declaration (a shared
invariant, an ordering guarantee, a lifetime that cannot be split). An undocumented violation is always
wrong.

## Checklist

Before committing code, verify:

- [ ] Each module or service can be described in one sentence without "and"
- [ ] No unit both performs effects and holds a non-trivial pure algorithm — the algorithm is a plain function
- [ ] A service's operations share one cohesive set of state, not two groups over disjoint state
- [ ] A change to one concern (requests, storage, presentation) touches one module
- [ ] Deliberate co-location of concerns is explained in a comment at the declaration

## References

- [principle-law-of-demeter](principle-law-of-demeter.md) - Related: Overloaded units are the ones callers end
  up navigating through
- [principle-information-hiding](principle-information-hiding.md) - Related: A module can only own one
  responsibility if callers cannot reach past its surface

## External References

- [SOLID: The Single Responsibility Principle (Uncle Bob)](https://blog.cleancoder.com/uncle-bob/2014/05/08/SingleReponsibilityPrinciple.html)
