cask "lint-trap" do
  # PLACEHOLDERS. The release workflow rewrites the next two lines with
  # scripts/bump-cask.sh before it opens the pull request in the tap.
  version "0.0.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/token-laundry/lint-trap/releases/download/v#{version}/LintTrap-#{version}.dmg"
  name "Lint Trap"
  desc "Shows disk health, what uses the space and what is safe to remove"
  homepage "https://github.com/token-laundry/lint-trap"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "LintTrap.app"

  # Lint Trap is signed ad hoc and not notarized, so Gatekeeper blocks a
  # quarantined copy on first launch. See the caveats.
  postflight_steps do
    run "/usr/bin/xattr",
        args:         ["-dr", "com.apple.quarantine", "{{appdir}}/LintTrap.app"],
        must_succeed: false
  end

  uninstall quit: "dev.tokenlaundry.linttrap"

  zap trash: [
    "~/Library/Application Support/LintTrap",
    "~/Library/Logs/LintTrap",
    "~/Library/Preferences/dev.tokenlaundry.linttrap.plist",
  ]

  caveats <<~EOS
    Lint Trap is signed ad hoc and is not notarized by Apple. To let it start,
    this cask removes the com.apple.quarantine attribute from the installed
    app, which skips the Gatekeeper check on first launch. If the app is still
    blocked, run:
      xattr -dr com.apple.quarantine "#{appdir}/LintTrap.app"

    To check where the download came from:
      gh attestation verify LintTrap-#{version}.dmg --repo token-laundry/lint-trap

    An ad hoc signature has no stable identity, so macOS forgets the Full Disk
    Access grant after every update. Turn it on again in
    System Settings > Privacy & Security > Full Disk Access.
  EOS
end
