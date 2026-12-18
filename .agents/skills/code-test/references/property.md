# Property tests

A property test states something that holds for every input, and `@effect/vitest` checks it against many inputs
generated from a `Schema`. Use one for a Schema, a decoder or encoder, or a pure function with an invariant:
an example test checks only the payloads its author thought of.

Effect ships its own generator in `effect/Arbitrary`. Do not add `fast-check`.

Every example below is taken from [`test/property.test.ts`][src], which runs in CI
with `just test`.

## Writing one

`it.prop(name, arbitraries, fn)` checks a synchronous property. `fn` receives the generated values in the shape of
`arbitraries` (a tuple here) and passes when it returns `true` or nothing. It fails when it returns `false` or throws,
so a failed `expect` falsifies it too.

```ts
it.prop('completion stays between 0 and 1', [Tasks], ([tasks]) => {
  const share = completion(tasks);
  return share >= 0 && share <= 1;
});
```

Source: [`test/property.test.ts`][src].

`it.effect.prop` checks a property that returns an Effect. A typed failure, a defect or a failed assertion
falsifies it.

```ts
it.effect.prop('decoding an encoded task gives the task back', [Task], ([task]) =>
  Effect.gen(function* () {
    const encoded = yield* Schema.encodeEffect(Task)(task);
    const decoded = yield* Schema.decodeUnknownEffect(Task)(encoded);
    expect(decoded).toEqual(task);
  }),
);
```

Source: [`test/property.test.ts`][src].

Compare with `toEqual`, not `toStrictEqual`: generated objects may have a null prototype, which `toStrictEqual`
reports as a difference although the decoder is right.

## Inputs

Pass a `Schema` directly as an arbitrary: it generates values of the Schema's decoded type, `[Task]` above.
When the input needs adjusting, derive an `Arbitrary` with `Arbitrary.schema` and change it with the combinators
in `effect/Arbitrary` (`array`, `map`, `filter`, `flatMap`):

```ts
const Tasks = Arbitrary.array(Arbitrary.schema(Task), { maxLength: 20 });
```

Source: [`test/property.test.ts`][src].

Prefer a Schema check over `Arbitrary.filter`: a filtered-out value counts as a discard, and too many discards end
the run as exhausted.

## Properties worth writing

- **Round-trip.** Decoding an encoded value gives the value back. It catches an encoder that loses information,
  such as a number written with too few decimals. See the `it.effect.prop` example above.
- **Decoding never throws.** For any input, decoding succeeds or fails with a typed `SchemaError`. Generate any
  value in each field so the decoder also sees wrong types:

  ```ts
  const AnyFields = Schema.Struct({
    id: Schema.Unknown,
    number: Schema.Unknown,
    status: Schema.Unknown,
    estimate: Schema.Unknown,
  });

  it.prop('decoding never throws: it succeeds or fails with a SchemaError', [AnyFields], ([input]) => {
    const exit = Schema.decodeUnknownExit(Task)(input);
    if (Exit.isFailure(exit)) {
      expect(Exit.findErrorOption(exit)).toMatchObject({ _tag: 'Some', value: { _tag: 'SchemaError' } });
    }
  });
  ```

  Source: [`test/property.test.ts`][src].

- **A stated invariant.** A function's documented guarantee holds for every input, such as `completion` staying
  between 0 and 1 in the `it.prop` example above.

## Reading a failure

A falsified property fails the test with the shrunk counterexample: the smallest failing input found after the
first one. With an encoder that keeps two decimals, the round-trip fails with:

```text
Error: Property falsified after 1 run(s) and 64 shrink(s)
Shrunk input: [{
  "id": "\u0000",
  "number": 0n,
  "status": "done",
  "estimate": 5e-324
}]
Failure: AssertionError: expected { id: '\u0000', number: 0n, …(2) } to deeply equal { id: '\u0000', number: 0n, …(2) }
Replay: [0,"-4151758693094753",0,0,[0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"PropertyError"]
```

- **Shrunk input** is the value to reason about. The fields left at their smallest value (`"\u0000"`, `0n`) do not
  matter; the one that did not shrink away (`estimate`) carries the fault.
- The input is printed as JSON, which shows `-0` as `0`. When the shrunk input looks equal to the output, check
  for `-0`, a null prototype or a `bigint`.
- **Replay** is a token; its second element is the seed of the run.

While fixing, pass the seed through the test options as the fourth argument so every run generates the same
inputs, then remove it once the test passes:

```ts
it.effect.prop('decoding an encoded task gives the task back', [Task], ([task]) => /* … */, {
  arbitrary: { seed: '-4151758693094753' },
});
```

Source: [`test/property.test.ts`][src].

`{ arbitrary: { replay: '<token>' } }` instead reruns exactly the shrunk input without searching again. A replay
token ignores the other run options and can break across Effect releases. Never commit a pinned seed or replay token:
a fixed seed stops the test finding new inputs.

The other run options (`runs`, default 100; `maxShrinks`; `size`) sit in the same `arbitrary` object. Keep the
defaults.

## When not to use one

- No invariant can be stated: the expected output can only be written down case by case.
- One example already says everything, such as a constant mapping or a single error branch. Write an `it.effect`
  example test instead.

[src]: https://github.com/LNSD/selectrica/blob/main/test/property.test.ts
