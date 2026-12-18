---
name: "tests-properties"
description: "Property tests over generated inputs: the Schema as the arbitrary, it.prop and it.effect.prop, the properties worth stating and the run options left at their defaults. Load when writing a property test for a Schema, a decoder or encoder, or a pure function with an invariant"
type: "core"
scope: "global"
---

# Property Tests

**A property test states what holds for every input.** An example test checks only the payloads its author
thought of; a property is checked against many inputs generated from a Schema, so the test is named after the
invariant, not an example.

## Generate inputs from the Schema

Pass a `Schema` directly as the arbitrary. It generates values of the Schema's decoded type, so the test
needs no second definition of the input. When the input needs adjusting, derive an arbitrary with
`Arbitrary.schema` and change it with the combinators in `effect/Arbitrary`.

```ts
// ✅ Good — the generator is derived from the Schema and bounded in size.
const Orders = Arbitrary.array(Arbitrary.schema(Order), { maxLength: 20 });
```

Express a constraint in the Schema, not in a filter over the generated values. A filtered-out value counts as
a discard, and too many discards end the run as exhausted, so the test checks fewer inputs than it reports.

```ts
// ❌ Bad — half the generated orders are discarded, and the run can exhaust.
const PaidOrders = Arbitrary.filter(Arbitrary.schema(Order), (order) => order.paid);
```

Use the generator that ships with Effect, in `effect/Arbitrary`. A second generator library is not added to
the project for property tests.

## Choose the runner by the property's result

`it.prop` checks a synchronous property. Its function receives the generated values in the shape of the
arbitraries and passes when it returns `true` or nothing. It fails when it returns `false` or throws, so a
failed `expect` falsifies the property too.

`it.effect.prop` checks a property that returns an Effect. A typed failure, a defect or a failed assertion
falsifies it. Use it whenever the property `yield*`s an Effect.

```ts
// ❌ Bad — the Effects are never run, so the property passes whatever the codec does.
it.prop('decoding an encoded order gives the order back', [Order], ([order]) => {
  Schema.decodeUnknownEffect(Order)(Schema.encodeEffect(Order)(order));
  return true;
});

// ✅ Good — the Effects run, and a failure or a difference falsifies the property.
it.effect.prop('decoding an encoded order gives the order back', [Order], ([order]) =>
  Effect.gen(function* () {
    //* When
    const encoded = yield* Schema.encodeEffect(Order)(order);
    const decoded = yield* Schema.decodeUnknownEffect(Order)(encoded);

    //* Then
    expect(decoded).toEqual(order);
  }),
);
```

## State the properties worth writing

- **Round trip.** Decoding an encoded value gives the value back. It catches an encoder that drops
  information. Compare the result as the caller relies on it; see [tests-assertions](tests-assertions.md).
- **Decoding never throws.** For any input, decoding succeeds or fails with a typed `SchemaError`. Generate
  any value in each field, so the decoder also sees values of the wrong type. A boundary Schema's accept and
  reject cases are in [ts-effect-schema-decode](ts-effect-schema-decode.md).
- **A stated invariant.** A function's documented guarantee holds for every input, such as a ratio that stays
  between 0 and 1.

## Leave the run options at their defaults

A pinned seed or replay token makes the run generate the same inputs every time, so it stops finding new ones.
Never commit one. Keep the run options at their defaults: the number of runs, the shrink limit and the size.
A seed is passed only while a falsified property is being fixed, and removed once it passes.

## Skip a property that has no invariant

Write an example test instead when no invariant can be stated, so the expected output can only be written down
case by case. Write one too when a single example already says everything, such as a constant mapping or one
error branch.

## Checklist

- [ ] The input is the Schema, or an arbitrary derived from it with `Arbitrary.schema`.
- [ ] A constraint is written in the Schema, not in a filter that discards generated values.
- [ ] The generator is the one Effect ships, and no second generator library is added.
- [ ] A synchronous property uses `it.prop`; a property that returns an Effect uses `it.effect.prop`, and runs it.
- [ ] The property states a round trip, a decoder that never throws or a stated invariant.
- [ ] No seed or replay token is committed, and the run options keep their defaults.
- [ ] A property with no stated invariant is written as an example test.

## References

- [tests-assertions](tests-assertions.md) - Related: Comparing a generated record with `toEqual` and checking the failure
- [ts-effect-schema-decode](ts-effect-schema-decode.md) - Related: Accept and reject cases for a boundary Schema
