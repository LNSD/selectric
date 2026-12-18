---
name: "principle-symmetry"
description: "Symmetry — express the same idea the same way everywhere: functions answering the same question take the same parameter order and return the same shape, near-duplicates keep an identical skeleton so only the lines that must differ do, every statement in a body sits at one level of abstraction, sibling branches all delegate or all inline, paired operations live together in one vocabulary, and sibling modules in one role share a layout; no shape is matched that the behaviour does not match, and a deliberate asymmetry carries a comment. Load when writing something that resembles existing code, or reviewing sibling functions, branches, services or modules"
type: "principle"
scope: "global"
---

# Symmetry (Express the Same Idea the Same Way)

## Rule

The same idea is expressed the same way everywhere it appears. Two pieces of code that are almost the same
are split so the identical parts are literally identical and the differing parts are the only visible
difference.

1. **One idea, one shape.** Two functions answering the same question take parameters in the same order,
   return the same shape, and spell absence and failure the same way. Two values playing the same role expose
   the same entry point, so a caller holds either one the same way.
2. **Near-duplicates keep an identical skeleton.** Same step order, local names, and error handling. Only
   the lines that must diverge differ.
3. **One level of abstraction per function.** Every statement in a body sits at the same altitude.
4. **Sibling branches carry comparable weight.** The cases of one `switch` or `Match` all delegate, or all
   inline.
5. **Paired operations stay paired.** Encode and decode, acquire and release, save and load sit in the same
   module, at the same level, in the same vocabulary. `principle-least-surprise` owns the inverse's name.
6. **Sibling modules in the same role share a layout.** They expose the same entry points in the same file
   positions.

Symmetry is not deduplication. Two symmetric copies with one visible difference are a good outcome: whether
they are one fact worth extracting is a separate decision, and symmetry is what makes it easy to take.

## Examples

1. **One idea, one shape**
   Three lookups in a cache of server data that answer the same question: what is stored under this id.

```ts
// ❌ Bad — the id moves between first and last parameter, and "not there" is spelled three
// ways; a screen written against one treated `undefined` as loaded-but-empty and showed a
// blank issue where the other two would have reported it missing.
declare const cachedIssue: (id: IssueId, cache: Cache) => Issue | undefined;
declare const cachedAgent: (cache: Cache, id: AgentId) => Effect.Effect<Agent, NotCached>;
declare const cachedProject: (cache: Cache, id: ProjectId) => Option.Option<Project> | null;
```

```ts
// ✅ Good — cache first, id second, absence is an Option.
declare const cachedIssue: (cache: Cache, id: IssueId) => Option.Option<Issue>;
declare const cachedAgent: (cache: Cache, id: AgentId) => Option.Option<Agent>;
declare const cachedProject: (cache: Cache, id: ProjectId) => Option.Option<Project>;
```

2. **Near-duplicates keep an identical skeleton**
   Two functions that read a saved value back from storage, one for drafts and one for preferences. They stay
   two functions.

```ts
// ❌ Bad — the same steps in a different order under different names, with the error mapped
// in only one; a fix to the "nothing saved yet" case landed in one and was missed in the other.
const loadDraft = (store: KeyValueStore, key: string) =>
  store.read(key).pipe(
    Effect.flatMap(Schema.decodeUnknownEffect(Schema.NullOr(Schema.fromJsonString(Draft)))),
    Effect.map((draft) => draft ?? emptyDraft),
    Effect.mapError((cause) => new StoredValueError({ key, cause })),
  );

const readPreferences = (key: string, store: KeyValueStore) =>
  Effect.flatMap(store.read(key), (raw) =>
    raw === null ? Effect.succeed(defaultPreferences) : Schema.decodeUnknownEffect(Schema.fromJsonString(Preferences))(raw),
  );
```

```ts
// ✅ Good — identical skeleton; the schema and the fallback are the two lines that differ.
const loadDraft = (store: KeyValueStore, key: string) =>
  store.read(key).pipe(
    Effect.flatMap(Schema.decodeUnknownEffect(Schema.NullOr(Schema.fromJsonString(Draft)))),
    Effect.map((draft) => draft ?? emptyDraft),
    Effect.mapError((cause) => new StoredValueError({ key, cause })),
  );

const loadPreferences = (store: KeyValueStore, key: string) =>
  store.read(key).pipe(
    Effect.flatMap(Schema.decodeUnknownEffect(Schema.NullOr(Schema.fromJsonString(Preferences)))),
    Effect.map((preferences) => preferences ?? defaultPreferences),
    Effect.mapError((cause) => new StoredValueError({ key, cause })),
  );
```

3. **One altitude, comparable branches**
   A dispatch over the events a live update stream delivers.

```ts
// ❌ Bad — two cases state what happens and the third states how; a second screen copied
// the short cases and forgot to drop the deleted issue's unread mark.
switch (event._tag) {
  case "IssueCreated":
    return addIssue(state, event.issue);
  case "IssueUpdated":
    return replaceIssue(state, event.issue);
  case "IssueDeleted": {
    const issues = state.issues.filter((issue) => issue.id !== event.id);
    const unread = state.unread.filter((id) => id !== event.id);
    return { ...state, issues, unread };
  }
}
```

```ts
// ✅ Good — every case states an intention; the cleanup lives with the other transitions.
switch (event._tag) {
  case "IssueCreated":
    return addIssue(state, event.issue);
  case "IssueUpdated":
    return replaceIssue(state, event.issue);
  case "IssueDeleted":
    return forgetIssue(state, event.id);
}
```

## Why It Matters

Asymmetry is paid on every read. A reader who has understood one member of a pair should skip the other. When
the shapes disagree, the reader reads both in full and diffs them by hand. That cost is invisible in a diff
and unbounded over a file's life.

Asymmetry is paid again in bugs. A reviewer's strongest tool is noticing that two things that should match do
not. A fix applied to one variant and missed in the other passes review because nothing looks out of place.
Mixed altitude hides effects from the call site. An unbalanced branch hides a procedure inside a case label.

Symmetry compounds. When every service exposes the same entry points in the same position, a reader lands in an
unfamiliar one already knowing where to look. That return is available only while the consistency holds
everywhere.

## Pragmatism Caveat

False symmetry is worse than asymmetry. A matching shape claims that the behaviour matches, and a reader acts
on the claim. A branch is not padded to balance it. A function that cannot fail is not given an `Effect` with an
error channel to line up with its neighbour. A service that owns nothing is not given a release step.

Symmetry is bounded by the seams around it. A library dictates its own parameter order, error shape and
wording. The foreign shape is matched at the boundary, translated there, and the project's shape used
everywhere else. Two variants diverging permanently break their symmetry on purpose, and the cheapest way is
a rename, so the reader stops expecting a pair.

Symmetry broken deliberately carries a comment at the declaration. An undocumented asymmetry is always
wrong: the next reader cannot tell it from the copy nobody updated.

## Checklist

Before committing code, verify:

- [ ] Functions answering the same question take the same parameter order and return the same shape
- [ ] Absence and failure are spelled the same way across functions playing the same role
- [ ] Near-duplicate bodies share step order, local names, and error handling; only the intended lines differ
- [ ] No function body mixes statements that name an intention with statements that perform the mechanism
- [ ] Sibling cases of a `switch` or `Match` all delegate or all inline; none hides a procedure
- [ ] Every encode, acquire, or save has its inverse in the same module at the same level
- [ ] Modules playing the same role expose the same entry points in the same positions
- [ ] No shape was matched that the behaviour does not match, and no branch was padded to balance it
- [ ] Any deliberate asymmetry carries a comment saying why

## References

- [principle-least-surprise](principle-least-surprise.md) - Related: Owns the naming contract for paired
  operations; a symmetric shape makes a name's prediction hold

## External References

- [Symmetry, in Kent Beck's Implementation Patterns](https://blog.iterate.no/2012/06/20/programming-like-kent-beck/)
- [Mastering Programming — Kent Beck](https://tidyfirst.substack.com/p/mastering-programming)
- [The Value of Symmetry — Scott Allen](https://odetocode.com/blogs/scott/archive/2011/02/07/the-value-of-symmetry.aspx)
- [Consistency creates cognitive leverage — A Philosophy of Software Design](https://danlebrero.com/2021/02/24/philosophy-of-software-design-summary/)
- [Single Level of Abstraction Principle](https://principles-wiki.net/principles:single_level_of_abstraction)
