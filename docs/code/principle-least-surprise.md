---
name: "principle-least-surprise"
description: "Principle of Least Surprise — code behaves as its name, signature and shape predict, following TypeScript and Effect conventions first and this project's settled vocabulary second: a name predicts cost and failure, a function that performs I/O or can fail returns an Effect while a plain return type means a pure call, a constructor or getter never performs I/O, a resource is acquired and released in a scoped Layer, related parameters go in an options object rather than a positional boolean, and a function named for a lookup never also writes; deviations are documented at the declaration. Load when naming a function, service or type, adding a getter, constructor or resource lifecycle, or reviewing an API surface"
type: "principle"
scope: "global"
---

# Principle of Least Surprise (Principle of Least Astonishment)

## Rule

Code must behave the way a reader predicts from its name, signature, and shape. What a function returns, what
it touches, what it costs, and whether it can fail should be guessable without opening it. **TypeScript and
Effect conventions are the first reference, and this project's own settled vocabulary is the second**: once a
word is used consistently here, it wins over a synonym imported from elsewhere.

1. **A name predicts behaviour, cost, and failure.** `issueTitle(issue)` reads a field. `fetchIssue(id)` goes
   to the network and can fail. A name that hides a request or a scan of every cached item has mispriced
   itself, and callers will put it in a render loop.
2. **The return type tells the truth.** A function that performs I/O, reads a service, or can fail returns an
   `Effect` whose error channel names its failures. A plain return type promises a pure, total call. Never hide
   a request behind a `Promise` started inside a function that looks synchronous.
3. **Construction reveals its cost.** A constructor or object literal does not connect, read, or subscribe. A
   value that must acquire a resource before it is usable is provided by a `Layer` built with
   `Effect.acquireRelease`, so no instance is observably half-initialised and no method needs a readiness
   guard, and its release runs when the scope closes.
4. **Paired names.** If the project uses `encode`/`decode`, do not introduce `serialize`/`parse` for the same
   idea. The inverse of `add` is `remove`, not `deleteItem`.
5. **A getter reads a field.** Property syntax promises a cheap, pure read. React renders, `JSON.stringify` and
   log lines evaluate getters without anyone deciding to. Anything that decodes, walks a collection, or reads
   storage is a function whose name says so.
6. **Parameters.** More than two or three related inputs go in a named options object, never a positional
   `boolean`. `listIssues(workspace, true, false)` cannot be reviewed.
7. **No hidden effects.** A function named for a lookup does not write to storage, send a request, or mutate
   module state. Where a lookup and an effect both exist, they are two functions.

## Examples

1. **A constructor does not connect; a scoped Layer owns the lifecycle**
   A client that needs an open connection before any method works cannot be built by a plain constructor.

```ts
// ❌ Bad — the constructor opens the socket and returns at once. Every method needs a
// "has it opened yet?" guard, and the caller who forgets one sends into a closed socket.
class EventStream {
  private socket: WebSocket | undefined;
  constructor(url: string) {
    const socket = new WebSocket(url);
    socket.onopen = () => {
      this.socket = socket;
    };
  }
  send(message: string): void {
    this.socket?.send(message); // silently dropped until the socket opens
  }
}
```

```ts
// ✅ Good — the Layer hands out a stream that is open by construction, and the scope
// closes it; no caller can hold a stream that is not ready.
class EventStream extends Context.Service<EventStream, {
  readonly send: (message: string) => Effect.Effect<void>;
}>()("EventStream") {}

const EventStreamLive = Layer.effect(
  EventStream,
  Effect.gen(function* () {
    const socket = yield* Effect.acquireRelease(openSocket(streamUrl), closeSocket);
    return { send: (message) => Effect.sync(() => socket.send(message)) };
  }),
);
```

2. **A getter reads a field; a decode is a function returning an Effect**
   Property syntax sets the price the caller expects to pay.

```ts
// ❌ Bad — property syntax over a decode of the whole cached payload. A list renders it
// once per row, so a list of two hundred issues decodes the cache two hundred times, and
// a malformed cache crashes the render instead of failing an Effect.
class CachedInbox {
  get unreadCount(): number {
    return decodeInbox(this.rawPayload).filter((item) => !item.read).length;
  }
}
```

```ts
// ✅ Good — the cheap field stays a field; the decode is named, returns an Effect, and
// its failure is a tagged error the screen can report.
class CachedInbox {
  constructor(readonly rawPayload: unknown, readonly fetchedAt: Date) {}
}

const loadUnreadCount = (raw: unknown): Effect.Effect<number, InboxDecodeError> =>
  decodeInbox(raw).pipe(Effect.map((items) => items.filter((item) => !item.read).length));
```

3. **Separate the lookup from the effect**
   Only one of "which draft belongs to this issue" and "save it" writes anything.

```ts
// ❌ Bad — a name that reads like a query, a body that writes. A screen that called it
// to decide whether to show a "draft" badge cleared every draft it looked at.
const draftFor = (issue: IssueId) =>
  Effect.gen(function* () {
    const drafts = yield* DraftStore;
    const draft = yield* drafts.get(issue);
    yield* drafts.remove(issue); // hidden effect
    return draft;
  });
```

```ts
// ✅ Good — the lookup only reads; taking the draft says in its name that it removes it.
const draftFor = (issue: IssueId) =>
  Effect.gen(function* () {
    const drafts = yield* DraftStore;
    return yield* drafts.get(issue);
  });

const takeDraft = (issue: IssueId) =>
  Effect.gen(function* () {
    const drafts = yield* DraftStore;
    const draft = yield* drafts.get(issue);
    yield* drafts.remove(issue);
    return draft;
  });
```

## Why It Matters

Every broken convention forces a reader to open the implementation, and across an app that cost is paid mostly
in bugs. A screen calls whatever its name suggests is cheap, on every render; a name that hides a request or a
decode turns scrolling a list into a stall on a phone. A signature that hides a failure turns into a crash in
the hand instead of an error the user can act on.

Consistency also compounds. Because every effectful call returns an `Effect` and every pure one does not, a
reviewer reads the cost and the failure modes of a call site from its types alone. That inference is available
only while the convention holds everywhere; one function that starts a request behind a plain return type costs
every reader the habit.

## Pragmatism Caveat

A domain term beats a convention when it is genuinely clearer: `archive` on an issue beats `setArchived`
because archive is the word the product uses. Prefer the domain word only when it is *more* predictable, not
merely more clever.

Some deviations are imposed from outside. React requires a hook to be named `use…`, and a library dictates its
own method names, so match the foreign convention at the boundary and the project convention everywhere else.

When you deviate deliberately, as with a lookup that memoises or a function named for a dependency's
vocabulary, say why in a comment at the declaration. An undocumented deviation is always wrong; the next reader
cannot tell it from a mistake.

## Checklist

Before committing code, verify:

- [ ] A name predicts what the call costs: anything that requests, reads storage, or scans says so
- [ ] Every function that performs I/O or can fail returns an `Effect` with its failures in the error channel
- [ ] No constructor or getter performs I/O, decodes, or mutates
- [ ] A resource that must be opened is acquired in a `Layer` with `Effect.acquireRelease`, never in a constructor
- [ ] Paired operations reuse the project's existing verb pair rather than a synonym
- [ ] More than two or three related parameters are an options object; no positional `boolean`
- [ ] No function named for a lookup performs an effect; lookup and effect are separate functions
- [ ] Any intentional deviation is documented in a comment at the declaration

## References

- [principle-symmetry](principle-symmetry.md) - Related: A name predicts behaviour only while the same idea keeps
  the same shape everywhere it appears
- [principle-validate-at-edge](principle-validate-at-edge.md) - Related: A function whose parameter is a decoded
  type must behave as though it trusts it

## External References

- [Principle of Least Surprise (principles-wiki.net)](https://principles-wiki.net/principles:principle_of_least_surprise)
- [The Principle of Least Astonishment](https://dev.to/notmattlucas/the-principle-of-least-astonishment-3f9k)
- [What is the Principle of Least Astonishment?](https://softwareengineering.stackexchange.com/a/187462)
