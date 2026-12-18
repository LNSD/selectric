---
name: "principle-law-of-demeter"
description: "Law of Demeter — a function talks only to its immediate collaborators (its arguments, the values it creates, the services it was given) and never chains through one to reach something further, and it receives the value it uses rather than a container to dig through; chains over one logical value (pipe, Effect combinators, array methods) are not violations. Load when reviewing call chains, property access paths, service dependencies, or coupling concerns"
type: "principle"
scope: "global"
---

# Law of Demeter (Principle of Least Knowledge)

## Rule

A function may only talk to its immediate collaborators: its own arguments, the values it creates, and the
services it was given. Do not reach through chains of values to get at something buried deep in the object
graph.

If you write `a.b().c().run()` — or `a.b.c.run()` — you are violating the principle. Stop at `a.b()`: if you
need something from `c`, ask `a` (or `b`) to hand you the value, or accept the value as a parameter.

**Not violations**: chains where every link is the same logical value. A `pipe` of Effect combinators
(`fetchIssue(id).pipe(Effect.map(toRow), Effect.timeout("5 seconds"))`), array method chains
(`comments.filter(isUnread).map(toPreview)`), and reading a field of a value a direct collaborator returned
(`const page = yield* client.listIssues(query); page.issues`) are not reach-through — each step works on the
collaborator's own answer.

## Examples

1. **Ask the collaborator, don't navigate its internals**
   A cache owns its storage, its key scheme, and the decision of whether an entry is still fresh.

```ts
// ❌ Bad — reaches through the cache into its map and through the entry into its timestamps.
// This caller now depends on the key being the issue id, on entries being kept in a Map, and on
// the staleness rule being "older than five minutes". Any of the three changing breaks it, and
// nothing in the types says this caller exists.
const cachedIssue = (cache: IssueCache, id: IssueId): Option.Option<Issue> => {
  const entry = cache.entries.get(id)
  if (entry === undefined || Date.now() - entry.storedAt > 300_000) return Option.none()
  return Option.some(entry.issue)
}
```

```ts
// ✅ Good — one call to the immediate collaborator, which answers the question completely.
// The key scheme and the staleness rule stay the cache's business.
const cachedIssue = (cache: IssueCache, id: IssueId): Effect.Effect<Issue, IssueNotCached> =>
  cache.fresh(id)
```

2. **Receive the value, not the object graph that contains it**
   A request needs a base URL and a way to send HTTP requests. It should take exactly those two things.

```ts
// ❌ Bad — the function is handed the whole app context and digs for what it needs. It is coupled
// to the context's shape three levels down, and a test has to build a full context — session,
// settings, workspace and all — to call it once.
const listComments = (ctx: AppContext, issue: IssueId) =>
  ctx.session.workspace.server.http.get(`${ctx.session.workspace.server.baseUrl}/issues/${issue}/comments`)
```

```ts
// ✅ Good — declare the two collaborators the request actually uses. The caller that holds the
// context navigates it once, at the seam, and a test passes a URL and a stub client.
const listComments = (
  http: HttpGet,
  baseUrl: string,
  issue: IssueId,
): Effect.Effect<ReadonlyArray<Comment>, RequestFailed> => http.get(`${baseUrl}/issues/${issue}/comments`)
```

## Why It Matters

Reach-through chains turn a private implementation detail into a public contract by accident. When a cache
changes its key from the issue id to `(workspace, issue)`, every caller that read its map breaks — and nothing
told you those callers existed. Keeping to immediate collaborators lets a module restructure its internals as
long as its functions keep their meaning.

The second cost is testability: a function that navigates `ctx.session.workspace.server` can only be
exercised by building a whole context, so it ends up covered by a slow screen-level test, or not at all. A
function that takes a URL and a client is tested with two literals.

## Pragmatism Caveat

A short reach-through is occasionally the honest choice: navigating a plain record you own (a decoded
response, a route's search params) is reading data, not coupling. The rule targets navigation through
_behavioral_ values that could hide their internals. When you deliberately reach through one, add a comment
explaining why the alternatives (a delegating function on the direct collaborator, or passing the value in)
were rejected. An undocumented violation is always wrong.

## Checklist

Before committing code, verify:

- [ ] No expression navigates two or more levels into another module's values to reach behavior
- [ ] Functions accept the values they use (a URL, a client, an id) rather than a container to dig through
- [ ] Cross-module access goes through exported functions and services, never through another module's
      internal collections or state
- [ ] Chains on one logical value (`pipe`, Effect combinators, array methods, a decoded response) are not
      mistaken for violations
- [ ] Any deliberate reach-through is local and carries a comment with its rationale

## References

- [principle-single-responsibility](principle-single-responsibility.md) - Related: A module that must be
  navigated deeply usually owns too much
- [principle-information-hiding](principle-information-hiding.md) - Related: A surface that reveals its
  internals is what makes reach-through possible

## External References

- [Law of Demeter — Principle of Least Knowledge](https://dev.to/dazevedo/law-of-demeter-principle-of-least-knowledge-35l2)
