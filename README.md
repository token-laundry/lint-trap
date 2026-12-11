# Lint Trap

A macOS app that tells you how healthy your disk is, what is eating it, and what you can safely get back. It recommends and explains. You approve every cleanup.

Status: design accepted, implementation not started. There is nothing to install yet.

## What it will do

- Show disk state, trend, and a forecast of when the disk fills up.
- Explore the whole disk as a treemap.
- Recommend cleanups in three tiers: safe, review, and never recommended.
- Say for every item why it is safe, how it comes back, and exactly what will run.
- Cover what generic cleaners miss: AI tool data, model weights, container disks, build caches, leftovers of removed apps.

## What it will not do

- Delete anything without an explicit confirmation that lists exact paths.
- Ask for an admin password.
- Use the network, apart from an optional version check.
- Clean on a schedule, "optimize" memory, or show alarming counters.

## Install with Homebrew

Available once the first release is published and the tap exists:

```bash
brew install --cask token-laundry/tap/lint-trap
```

Lint Trap is signed ad hoc and not notarized. The cask removes the quarantine attribute so the app can start, and prints why. The `linttrap` CLI is not part of the cask yet: download it from the [release page](https://github.com/token-laundry/lint-trap/releases) or build from source. Details: [packaging/homebrew/README.md](packaging/homebrew/README.md).

## Build from source

Needs Xcode 16 or newer and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
make test     # build and run the tests
make app      # build build/LintTrap.app
make install  # copy the app to /Applications and linttrap to ~/.local/bin
```

## Docs

- [Design](docs/design.md)
- [Branching, commits and releases](docs/releasing.md)

## License

Apache-2.0, see [LICENSE](LICENSE) and [NOTICE](NOTICE). Part of [Token Laundry](https://github.com/token-laundry).
