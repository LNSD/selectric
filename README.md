<div align="center">

<img src="docs/assets/logo-rounded.svg" alt="Multica Mobile" width="80" />

# Multica Mobile

**A mobile client for [Multica](https://github.com/multica-ai/multica), the AI agent work-management platform.**

[Explore the docs](docs/README.md) · [Report Bug](https://github.com/LNSD/selectrica/issues/new?labels=bug) · [Request Feature](https://github.com/LNSD/selectrica/issues/new?labels=enhancement)

</div>

Selectrica (the project's codename) is an Expo app, written in TypeScript with React Native and expo-router. It talks to a
Multica server over the same HTTP API the `multica` CLI uses, through a client written with
[Effect](https://effect.website).

> [!NOTE]
> Selectrica is at the design stage: the app is a runnable skeleton with no features yet. The requirements and
> the decisions it is built to are recorded in [`docs/arch/`](docs/arch/) as they are made.

## Development

The toolchain (Node.js, [pnpm](https://pnpm.io), [just](https://just.systems) and the commit and docs
checkers) comes from the Nix flake in `flake.nix`. Install [Nix](https://nixos.org/download) with flakes
enabled, then enter the dev shell with `nix develop`, or let [direnv](https://direnv.net) load it from
`.envrc`. In the shell, `just --list` shows the recipes:

```bash
just install   # install the dependencies
just check     # type-check
just lint      # lint
just test      # run the tests
pnpm start     # start the Expo dev server
```

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Pull requests opened by autonomous
agents are closed without review.

## License

<sup>
Licensed under either of <a href="LICENSE-APACHE">Apache License, Version 2.0</a>
or <a href="LICENSE-MIT">MIT License</a>, at your option.
</sup>

<br>

<sub>
Unless you explicitly state otherwise, any contribution intentionally submitted
for inclusion in this project, as defined in the Apache-2.0 license, shall be
dual-licensed as above, without any additional terms or conditions.
</sub>
