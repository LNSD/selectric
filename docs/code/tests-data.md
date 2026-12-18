---
name: "tests-data"
description: "Example test data from faker: the locale import, a factory per type that returns the Schema's decoded type, the encoder for the wire payload, literals for asserted values, the fixed seed and reference date, and when not to use faker. Load when writing the data of an example test, adding a test factory or stubbing a response or service with generated values"
type: "core"
scope: "global"
---

# Test Data

**A test writes the values it is about and lets faker fill the rest.** A reader should tell at a glance which
field the case depends on. A record written out in full hides that field among twenty that do not matter.

## Write what the test is about, generate the rest

Write in the test every value it asserts on, and every value that selects the branch under test. Let faker
fill the other fields. Asserting on a field the factory generated is fine when the expected value is read
back from the input. An expected literal that the factory happened to produce is not: it passes by luck of
the seed and breaks when a field is added to the factory.

```ts
// ✅ Good — the expected title is read from the input, whatever faker generated.
const task = aTask();
expect(renderTitle(task)).toBe(task.title);

// ✅ Good — the status selects the branch, so the test writes it.
expect(isOpen(aTask({ status: 'blocked' }))).toBe(true);

// ❌ Bad — 'Vero tempora cum.' is what the seed happens to produce; a new field in the factory breaks it.
expect(renderTitle(aTask())).toBe('Vero tempora cum.');
```

Import `faker` from `@faker-js/faker/locale/en`. The package root loads every locale.

## Build values with a factory

A factory is a function that returns one valid value and takes overrides. When a `Schema` describes the value,
the factory returns the Schema's decoded `Type`, so it stops compiling when the Schema gains or changes a field.
Read the allowed options from the Schema, not from a copy of them.

```ts
// ✅ Good — one valid task; the test overrides what it is about.
const Task = Schema.Struct({
  id: Schema.NonEmptyString,
  estimate: Schema.BigIntFromString,
  title: Schema.String,
  status: Schema.Literals(['open', 'blocked', 'closed']),
});
type Task = typeof Task.Type;

const aTask = (over: Partial<Task> = {}): Task => ({
  id: faker.string.uuid(),
  estimate: faker.number.bigInt({ min: 1n, max: 40n }),
  title: faker.lorem.sentence(),
  status: faker.helpers.arrayElement(Task.fields.status.literals),
  ...over,
});
```

Build a list with `faker.helpers.multiple(() => aTask(), { count: 3 })`.

Keep a factory in the test file that uses it. Move it to a shared module once a second test file needs it.

## Encode the wire payload from the same value

A stub that answers with what the server sends gets the payload from the encoder. One factory serves both
sides, and the encoder rejects a factory value the Schema does not accept, such as one that fails a check
the type cannot express.

```ts
// ✅ Good — the encoder turns the bigint into the string the server sends.
const task = aTask();
const wire = Schema.encodeSync(Task)(task);
const decoded = yield* getTask(task.id).pipe(Effect.provide(respondWith(() => Response.json(wire))));
expect(decoded).toEqual(task);

// ❌ Bad — a second hand-written shape drifts from the Schema and the factory.
const wire = { ...task, estimate: String(task.estimate) };
```

A stub service returns factory values directly: `Layer.succeed(Tasks, { list: Effect.succeed([aTask()]) })`.

## Call faker as a plain function

Call faker synchronously, inside a factory or a test. Do not wrap it in an Effect service or layer: that adds a
requirement to every test and buys nothing for synchronous, seeded filler.

Never call a factory at module top level. Faker keeps one global generator, and a value built at import time
is generated before the per-test seeding runs.

## Rely on the same data every run

The setup file of both Vitest projects seeds faker with a fixed seed and a fixed reference date before each test.
A failure reproduces on the next run, and incremental mutation testing can reuse its results. Do not reseed in a
test.

Faker dates follow that reference date; the Effect `TestClock` starts at the epoch. A test that compares a faker
date with the Effect clock derives one from the other, by passing `refDate`:

```ts
// ✅ Good — the date is relative to the clock the code under test reads.
const now = yield* Clock.currentTimeMillis;
const task = aTask({ updatedAt: faker.date.recent({ days: 6, refDate: now }) });
```

## When not to use faker

- **A property test.** Generate from the Schema, as [tests-properties](tests-properties.md) states. Faker
  inside an `Arbitrary.map` repeats, but its values never shrink and are never hostile, the two reasons to
  write a property test.
- **A test with no incidental data.** A function of one string needs no factory.
- **A literal that is the point.** A not-found test asks for `'SEL-404'` because that key is what the case is about.

## Checklist

- [ ] Every value the test asserts on, or that selects the branch, is written in the test or read back from the input
- [ ] No expected literal depends on what the seed produced
- [ ] `faker` is imported from `@faker-js/faker/locale/en`
- [ ] A factory returns the Schema's decoded `Type`, takes overrides and lives in the test file until a second file needs it
- [ ] A wire payload comes from `Schema.encodeSync`, not from a second hand-written shape
- [ ] Faker is called as a plain function inside a factory or test, never at module top level, in a layer or in a property test
- [ ] A faker date compared with the Effect clock is derived from it with `refDate`

## References

- [tests-properties](tests-properties.md) - Related: Generated inputs for a property test, from the Schema
- [tests-assertions](tests-assertions.md) - Related: Comparing a decoded record with `toEqual`
