# Listy: common dev tasks.
#
# The Xcode project is generated from project.yml (XcodeGen) and git-ignored, so every target
# regenerates it first.
#
#   make run     Build a Debug .app and launch it
#   make build   Build a Debug .app
#   make test    Run the unit tests (model rules and contrast invariants)
#   make icon    Redraw the app icon

PROJECT := Listy.xcodeproj
SCHEME  := Listy
DERIVED := build
APP     := $(DERIVED)/Build/Products/Debug/Listy.app

.PHONY: run build test icon

run: build
	-pkill -x Listy
	open "$(APP)"

build:
	xcodegen generate --quiet
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) \
	  -configuration Debug -derivedDataPath $(DERIVED) -quiet build

test:
	xcodegen generate --quiet
	set -o pipefail; xcodebuild test -project $(PROJECT) -scheme $(SCHEME) \
	  -derivedDataPath $(DERIVED) -destination 'platform=macOS' 2>&1 \
	  | grep -E "Executed [0-9]+ test|: error:|TEST FAILED|XCTAssert" | sort -u

icon:
	swift Tools/generate-icon.swift
