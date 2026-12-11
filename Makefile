PREFIX ?= $(HOME)/.local
APP_DIR ?= /Applications
DERIVED := build/DerivedData
APP := build/LintTrap.app

.PHONY: build test project app install release-local clean

build:
	swift build

test:
	swift test

project:
	xcodegen generate --quiet

app: project
	xcodebuild -project LintTrap.xcodeproj -scheme LintTrapApp -configuration Release \
		-destination 'generic/platform=macOS' -derivedDataPath $(DERIVED) -quiet build
	rm -rf $(APP)
	cp -R $(DERIVED)/Build/Products/Release/LintTrap.app $(APP)
	@echo "Built $(APP)"

install: app
	swift build -c release --product linttrap
	rm -rf "$(APP_DIR)/LintTrap.app"
	cp -R $(APP) "$(APP_DIR)/LintTrap.app"
	mkdir -p "$(PREFIX)/bin"
	cp .build/release/linttrap "$(PREFIX)/bin/linttrap"
	@echo "Installed LintTrap.app to $(APP_DIR) and linttrap to $(PREFIX)/bin"

# Builds the release artifacts into build/dist, as the release workflow does.
release-local:
	scripts/release-build.sh

clean:
	rm -rf .build build LintTrap.xcodeproj
