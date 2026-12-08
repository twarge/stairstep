#!/bin/zsh
# Regenerates Stairstep's screenshots, light and dark, on the Mac and iPhone.
#
#   scripts/screenshots.sh [-o <folder>] [--no-build] [--install] [macos] [iphone]
#
# Each run builds the app and captures every shot below in both appearances,
# with the bundled demo model (App/Resources/Stair Demo.step) seen from a fixed
# camera. Sources/Stairs/ScreenshotMode.swift explains the launch arguments
# that set the camera, the cross section and the measurement. With --install
# the images go into docs/screenshots/ as AVIF, where README.md (Stairstep's
# web page) shows them. scripts/screenshots/kit.sh has the rest: the options,
# where files go, and what the Mac shots need.
#
# Stairstep-iPad.avif in docs/screenshots is still the one made by hand for
# the website, with no dark version: it is in landscape, and nothing turns a
# simulator without a window in Xcode 27 (simctl cannot, and iPadOS ignores an
# app's own request). When something can, add "ipad" here with
# IPAD="iPad Pro 13-inch (M5)" (2064x2752, the App Store's iPad size) and the
# same arguments as the iPhone; kit_frame already frames a landscape capture.
set -euo pipefail
cd "${0:A:h}/.."

APP=Stairstep
PLATFORMS=(macos iphone)
source scripts/screenshots/kit.sh
kit_start "$@"

APPEARANCES=(light dark)
BUNDLE_ID=com.twarge.app.Stairs
DERIVED=build/ScreenshotsDerivedData
IPHONE="iPhone 17 Pro"                    # 1206x2622, the App Store's 6.3-inch size
DEMO="App/Resources/Stair Demo.step"

# The viewer's settings as a new user has them, whatever a test left behind.
VIEW=(-sidebarVisibility detailOnly -distractionFreeMode NO -useRealityKitRenderer NO
      -cameraProjection perspective -showsGrid YES -showsAxes NO -showsFloor NO
      -showsWireframe NO -usesOriginalColors YES -usesColoredAccentLights YES)

# Cameras: azimuth and elevation in degrees, then distance as a multiple of
# the opening view's (34.8,23.9,1).
MAIN_CAMERA=34.8,23.9,1.3
IPHONE_CAMERA=34.8,23.9,2.1
# The measurement shot cuts the stair down the middle (X = 0) and measures
# from the top step's nosing to the inner corner of the first step, both on
# the cut: 14.907 mm. Points are in the scene's Y-up model space, so the
# file's (x, y, z) is (x, z, -y).
MEASUREMENT=(-ScreenshotCamera 52,22,1 -ScreenshotSection x:0
             -ScreenshotMeasure "0,20,-13.33333;0,6.66667,-6.66667")

kit_step "Copying the demo model"
mkdir -p "$KIT_WORK/demo"
cp "$DEMO" "$KIT_WORK/demo/"

if kit_wants iphone; then
    if (( KIT_BUILD )); then
        kit_step "Building for the iOS Simulator"
        xcodebuild -project Stairstep.xcodeproj -scheme Stairstep -configuration Debug \
            -destination 'generic/platform=iOS Simulator' -derivedDataPath $DERIVED -quiet build
    fi
    kit_step "Preparing $APP Screenshots ($IPHONE)"
    udid=$(kit_sim "$IPHONE")
    kit_sim_install $udid $DERIVED/Build/Products/Debug-iphonesimulator/Stairstep.app
    ready=$(kit_sim_data $udid $BUNDLE_ID)/tmp/ScreenshotReady

    # kit_sim_shot, waiting first for the app to say the model is on screen
    # (ScreenshotMode.readyMarker): the document launch screen stands blank
    # for a while before the demo model opens, long enough to look settled.
    iphone_shot() {  # out file, launch arguments...
        local out=$1 waited; shift
        xcrun simctl terminate $udid $BUNDLE_ID 2>/dev/null || true
        rm -f "$ready"
        xcrun simctl launch $udid $BUNDLE_ID "$@" >/dev/null || kit_fail "could not launch $BUNDLE_ID"
        for waited in {1..240}; do
            [[ -f $ready ]] && break
            sleep 0.5
        done
        [[ -f $ready ]] || kit_warn "$APP never said the model was ready"
        KIT_UDID=$udid
        kit_settle "$KIT_OUT/capture/$out" iphone_capture
        kit_frame "$KIT_OUT/capture/$out" "$IPHONE" "$KIT_OUT/web/$out"
    }
    iphone_capture() { xcrun simctl io $udid screenshot --type=png "$1" >/dev/null 2>&1; }

    for look in $APPEARANCES; do
        kit_sim_appearance $udid $look
        kit_step "iPhone $look"
        iphone_shot "$(kit_name iPhone "" $look)" \
            -ScreenshotMode YES -OpenDemoModel YES -ScreenshotCamera $IPHONE_CAMERA $VIEW
    done
    xcrun simctl terminate $udid $BUNDLE_ID 2>/dev/null || true
    kit_sim_appearance $udid light
    xcrun simctl shutdown $udid 2>/dev/null || true
fi

if kit_wants macos; then
    if (( KIT_BUILD )); then
        kit_step "Building for macOS"
        xcodebuild -project Stairstep.xcodeproj -scheme Stairstep -configuration Debug \
            -destination 'platform=macOS,arch=arm64' -derivedDataPath $DERIVED CODE_SIGNING_ALLOWED=NO -quiet build
    fi
    app=$(kit_mac_copy $DERIVED/Build/Products/Debug/Stairstep.app $BUNDLE_ID.screenshots)
    for look in $APPEARANCES; do
        kit_step "macOS $look main"
        kit_mac_shot "$app" "$(kit_name macOS "" $look)" --open "$KIT_WORK/demo/${DEMO:t}" -- \
            -ScreenshotMode YES -theme $look -ScreenshotWindow 720x580 -ScreenshotCamera $MAIN_CAMERA $VIEW
        # The page calls this one Stairstep-Measurement, with no platform.
        kit_step "macOS $look measurement"
        kit_mac_shot "$app" "$(kit_name Measurement "" $look)" --open "$KIT_WORK/demo/${DEMO:t}" -- \
            -ScreenshotMode YES -theme $look -ScreenshotWindow 720x580 $MEASUREMENT $VIEW
    done
fi

kit_finish
