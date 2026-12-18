# Reading a property test failure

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

`{ arbitrary: { replay: '<token>' } }` instead reruns exactly the shrunk input without searching again. A replay
token ignores the other run options and can break across Effect releases.
