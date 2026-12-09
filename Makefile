# Stairstep build orchestration.
#
# `make` / `make run` are exactly Xcode's ⌘B / ⌘R: the same project, scheme,
# configuration, destination, and default DerivedData, so make and Xcode share
# one incremental build. The project's OpenCascade target builds the static
# OpenCascade install for the platform being built when it is missing (through
# scripts/ensure-occt.sh), so `make`, `make ios` and Xcode itself all need no
# separate dependency step. The deps* targets run the same script directly.
#
#   make              build the macOS app, like pressing Build in Xcode,
#                     building the OpenCascade static libraries first if needed
#   make run          build and launch, like Build & Run
#   make release      the same build in the Release configuration
#   make ios          build the iOS app for the simulator
#   make spm          fast type-check build of the Swift package
#   make screenshots  regenerate the README's screenshots, light and dark
#   make help         list all targets
#
# Knobs (environment or make variables):
#   CONFIGURATION=debug|release   app build configuration (default debug)
#   JOBS=N                        parallel jobs for the OpenCascade builds

CONFIGURATION ?= debug
ifeq ($(CONFIGURATION),release)
XCODE_CONFIGURATION := Release
else
XCODE_CONFIGURATION := Debug
endif

PROJECT := Stairstep.xcodeproj
SCHEME := Stairstep
MACOS_DESTINATION := platform=macOS,arch=arm64

# The scheme's build product in Xcode's own DerivedData, straight from
# xcodebuild — the identical .app that pressing Run would launch.
BUILT_APP = $$(xcodebuild -project $(PROJECT) -scheme $(SCHEME) \
	-configuration $(XCODE_CONFIGURATION) -destination '$(MACOS_DESTINATION)' \
	-showBuildSettings 2>/dev/null \
	| awk -F' = ' '/ TARGET_BUILD_DIR = /{d=$$2} / FULL_PRODUCT_NAME = /{n=$$2} END{print d "/" n}')

# The app no longer links the XCFramework (Xcode resolves an XCFramework before
# any target runs, so one built during the build is never found); deps-all
# still assembles it because CI caches it alongside the installs.
# `make occt*` forces a rebuild of an install.
OCCT_XCFRAMEWORK := Vendor/OpenCascadeStatic/OpenCascadeStairs.xcframework/Info.plist

.PHONY: all app release run ios spm icon screenshots deps deps-ios deps-all \
	occt occt-ios occt-xcframework submodules \
	clean clean-occt help

all: app

## App

app: ## Build the macOS app, exactly like Xcode's Build (CONFIGURATION=debug|release)
	xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-configuration $(XCODE_CONFIGURATION) \
		-destination '$(MACOS_DESTINATION)' \
		build
	@echo $(BUILT_APP)

release: ## Build the macOS app in Release configuration
	$(MAKE) app CONFIGURATION=release

run: app ## Build and launch the macOS app, like Xcode's Build & Run
	open "$(BUILT_APP)"

ios: ## Build the iOS app for the arm64 simulator
	xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-configuration $(XCODE_CONFIGURATION) \
		-destination 'generic/platform=iOS Simulator' \
		build

spm: deps ## Build the Swift package (fastest full type-check)
	swift build

screenshots: ## Regenerate docs/screenshots (Mac, iPhone and iPad, light and dark); takes over the screen for the Mac shots
	scripts/screenshots.sh --install

icon: ## Regenerate the app icon (AppIcon.icon and the visionOS image stack) from its generator script
	swift scripts/generate_app_icon.swift

## Dependencies (vendored OpenCascade static builds)

deps: ## Ensure the macOS OpenCascade static libraries exist
	scripts/ensure-occt.sh macosx

deps-ios: ## Ensure the iOS device and simulator OpenCascade static libraries exist
	scripts/ensure-occt.sh iphonesimulator iphoneos

deps-all: deps deps-ios $(OCCT_XCFRAMEWORK) ## Ensure every OpenCascade artifact exists, the XCFramework included

# The XCFramework bundles the macOS, iOS, and iOS-simulator installs, so all
# three must exist before it can be assembled. Order-only, so a complete
# XCFramework is not reassembled on every run.
$(OCCT_XCFRAMEWORK): | deps deps-ios
	scripts/build-occt-xcframework.sh

occt: submodules ## Force-rebuild the macOS OpenCascade static libraries
	scripts/build-occt.sh

occt-ios: submodules ## Force-rebuild the iOS/simulator OpenCascade static libraries
	scripts/build-occt-ios.sh

occt-xcframework: ## Force-reassemble the OpenCascade XCFramework from the installs
	scripts/build-occt-xcframework.sh

submodules: ## Initialize the OCCT and RapidJSON source submodules
	git submodule update --init --recursive Vendor/OCCT Vendor/RapidJSON

## Housekeeping

clean: ## Clean the Xcode build folder and local build products (keeps the OpenCascade installs)
	xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-configuration $(XCODE_CONFIGURATION) \
		-destination '$(MACOS_DESTINATION)' \
		clean
	rm -rf build dist .build

clean-occt: ## Remove the generated OpenCascade installs (rebuilding takes a long time)
	rm -rf \
		Vendor/OpenCascadeStatic/macos-arm64 \
		Vendor/OpenCascadeStatic/ios-arm64 \
		Vendor/OpenCascadeStatic/ios-simulator-arm64 \
		Vendor/OpenCascadeStatic/OpenCascadeStairs.xcframework

help: ## List targets
	@awk -F':.*## ' '/^## /{printf "\n%s\n", substr($$0, 4)} /^[a-zA-Z][a-zA-Z0-9_-]*:.*## /{printf "  %-18s %s\n", $$1, $$2}' $(MAKEFILE_LIST)
