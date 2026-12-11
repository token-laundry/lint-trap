# Lint Trap

A macOS app that tells you how healthy your disk is, what is eating it, and what you can safely get back. It recommends and explains. You approve every cleanup.

Status: pre-release. The app is signed ad hoc and not notarized by Apple, so a downloaded copy needs one extra step on first launch. Expect rough edges, and keep a backup.

## What it does

- Shows the disk state (Healthy, Tight or Critical), free space, a forecast of when the disk fills up, what grew most this week, and the SMART status of the internal disk.
- Scans your home folder and matches it against a catalog of rules: build and package caches, AI model weights, container data, browser and app caches, old installers, stale project folders, leftovers of removed apps.
- Sorts findings into two tiers. Safe comes back by itself. Review comes back at a cost, such as a download or a rebuild.
- Says for every finding why it is there, how it comes back, and the exact paths or the exact command that will run.
- Lets you explore the home folder as a treemap next to an outline sorted by size.
- Keeps a history of free space and a log of every action, with Put Back for what went to the Trash.
- Sits in the menu bar as a small gauge, and can notify you when the disk gets tight.
- Offers the same scan and cleanup as a command line tool, `linttrap`.

## What it does not do

- Delete anything without your click on a sheet that lists the exact items.
- Ask for an admin password, install a helper or run anything as root.
- Use the network. An optional version check is planned and will be off by default. No analytics, no telemetry.
- Clean on a schedule, "optimize" memory, or show alarming counters.

## Install

macOS 14 or newer, Apple silicon or Intel. The full guide, with first launch, Full Disk Access and uninstall, is [docs/install.md](docs/install.md).

**From source.** Needs Xcode 16 or newer and [XcodeGen](https://github.com/yonaskolb/XcodeGen). A local build opens without a Gatekeeper prompt.

```bash
git clone https://github.com/token-laundry/lint-trap.git
cd lint-trap
make install   # the app to /Applications, linttrap to ~/.local/bin, its rules to ~/.local/share/linttrap
```

**From a release.** Once the first release is published: download `LintTrap-X.Y.Z.dmg` from the [release page](https://github.com/token-laundry/lint-trap/releases/latest), drag the app to Applications, then allow it once under System Settings > Privacy & Security > Open Anyway, or run:

```bash
xattr -dr com.apple.quarantine /Applications/LintTrap.app
```

To check that the download was built by this repository's release workflow:

```bash
gh attestation verify LintTrap-X.Y.Z.dmg --repo token-laundry/lint-trap
```

**With Homebrew.** Once the tap exists:

```bash
brew install --cask token-laundry/tap/lint-trap
```

The cask removes the quarantine attribute so the app can start, and prints why. The `linttrap` CLI is not part of the cask: take it from the release page or build from source.

## First scan

1. Open Lint Trap. Onboarding explains what the app does and offers Full Disk Access. That is optional: without it the app works and tells you which folders it skipped.
2. Start the first scan on the last onboarding step, or with Scan in the toolbar. A scan only reads.
3. Overview shows the state of the disk and how much the Safe and Review tiers hold.
4. Clean up lists the findings. Expand a row to see why it is there and what would run. Tick what you want gone and click the review button.
5. The sheet lists every path and command. Nothing has been removed until you click the run button on that sheet.

Because the signature is ad hoc, macOS forgets the Full Disk Access grant after every update. Turn it on again once per version, see [docs/install.md](docs/install.md#full-disk-access).

## Command line

```bash
linttrap status                    # disk health: state, free space, forecast, SMART status
linttrap scan                      # what the rules found, with tier and size
linttrap scan --full               # the same over the whole home folder
linttrap rules                     # the rule catalog
linttrap clean                     # print the plan for the pre-selected findings, change nothing
linttrap clean --rule <id> --yes   # carry out the plan for the named rules
```

- `status`, `scan`, `rules` and `clean` take `--json`.
- `clean` changes nothing without `--yes`. Without `--rule` the plan holds only what a scan pre-selects, which is the Safe tier.
- `--dry-run` runs every safety check and changes nothing.
- A plan that loses data for good needs `--accept-data-loss` on top of `--yes`.
- Exit codes: 0 ok, 1 error, 2 refused by the guard.

## Safety model

- Nothing is removed without an explicit click on a sheet that lists exact paths, commands and sizes. That sheet holds the only destructive button in the app.
- Safe findings are pre-selected. Review findings never are. Findings that lose data for good carry a warning, and the sheet keeps its button disabled until you tick "I understand this cannot be undone".
- Review items go to the Trash or through the owning tool's own command, so most can be put back.
- A guard checks every action right before it runs: the path must be inside your home folder and inside a root the rule declares, symlinks are not followed, and the item must be the one the scan saw. `~/Documents`, `~/Desktop`, `~/Pictures`, `~/.ssh`, `~/.gnupg`, Keychains, Mail, Messages, cloud-synced folders, `.git` folders and anything git tracks are refused whatever a rule says.
- If the rule catalog or the ignore list cannot be read, cleanup refuses to run.
- Every action is written to `~/Library/Logs/LintTrap/actions.jsonl`.
- "Never suggest this" on a finding adds its rule to `~/Library/Application Support/LintTrap/ignore.json`.

The full model is in [docs/design.md](docs/design.md), section 7.

## Contribute a rule

A rule is one JSON file. No Swift is needed for a rule that matches fixed paths.

1. Open an issue that says what the rule would remove and how it comes back.
2. Add `Sources/LintTrapKit/Resources/rules/<id>.json`. The file name must be the rule id. `linttrap rules --json` shows every existing rule, and [docs/design.md](docs/design.md), section 8, describes the format.

   ```json
   {
     "id": "example.cache",
     "name": "Example cache",
     "category": "apps",
     "tier": "safe",
     "detect": { "kind": "paths", "paths": ["~/Library/Caches/com.example.app"] },
     "remove": { "kind": "delete" },
     "why": "Downloaded files the app keeps for speed. It fetches them again when needed.",
     "restore": "Automatic. The first start after cleanup is slower."
   }
   ```

3. Pick the tier honestly. Safe only when the data regenerates by itself and holds no user state. Review when it costs a download, a rebuild or a setup step, with removal by `trash` or the owning tool's command. If something is gone for good, add a `dataLoss` sentence that says what.
4. Verify the path on a real Mac. Do not add a path from memory.
5. Add a fixture test for a match and for a non-match in `Tests/LintTrapKitTests`, next to the existing catalog tests. Tests only ever touch a temporary directory they created.
6. `swift test` validates the whole catalog. One invalid file fails it.
7. Open a PR with a conventional title such as `feat(rules): add the Example cache rule`. A rule that starts removing something it did not remove before says so in the PR description.

Working agreement and hard rules for all contributions: [CLAUDE.md](CLAUDE.md).

## Docs

- [Install, first launch, Full Disk Access, uninstall](docs/install.md)
- [Design](docs/design.md)
- [Branching, commits and releases](docs/releasing.md)
- [Manual test checklist](docs/manual-test.md)
- [Homebrew tap](packaging/homebrew/README.md)

## License

Apache-2.0, see [LICENSE](LICENSE) and [NOTICE](NOTICE). Part of [Token Laundry](https://github.com/token-laundry).
