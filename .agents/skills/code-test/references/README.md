# code-test references

Technique detail for the kinds of test that `/code-test` routes to. The entry's table chooses the kind of test;
a file here says how to write that kind well, with an example that runs in CI.

Each file covers one technique and is linked from the **Kind of test** cell of the row it serves. A row links only to a file that
exists. Until a technique has its file, follow the existing tests of that kind:

- Vitest with `it.effect`: `test/effect.test.ts`.
- Screen integration tests: `test/mobile/README.md`.
