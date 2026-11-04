# Meditaring tasks. Run `just` to list them.

set shell := ["bash", "-euo", "pipefail", "-c"]

project := "Meditaring.xcodeproj"
scheme := "Meditaring"
bundle_id := "com.sglavoie.meditaring"
derived := "build"
# Signing team for device builds. Override with MEDITARING_TEAM.
team := env("MEDITARING_TEAM", "MH33GYKDAW")
# Simulator used by `build`, `test` and `sim`. Override with MEDITARING_SIMULATOR.
simulator := env("MEDITARING_SIMULATOR", "iPhone 18 Pro")

[private]
default:
    @just --list

# Regenerate the Xcode project from project.yml
gen:
    xcodegen generate --quiet

# Compile for the simulator
build: gen
    xcodebuild build -project {{project}} -scheme {{scheme}} -destination "id=$({{just_executable()}} _sim-udid)" -derivedDataPath {{derived}} -quiet

# Run the unit tests on the simulator
test: gen
    xcodebuild test -project {{project}} -scheme {{scheme}} -destination "id=$({{just_executable()}} _sim-udid)" -derivedDataPath {{derived}} -quiet

# Build, install and launch on the simulator
sim: gen
    #!/usr/bin/env bash
    set -euo pipefail
    udid=$({{just_executable()}} _sim-udid)
    xcodebuild build -project {{project}} -scheme {{scheme}} -destination "id=$udid" -derivedDataPath {{derived}} -quiet
    xcrun simctl bootstatus "$udid" -b >/dev/null
    open -a Simulator
    xcrun simctl install "$udid" {{derived}}/Build/Products/Debug-iphonesimulator/Meditaring.app
    xcrun simctl launch --terminate-running-process "$udid" {{bundle_id}}

# Build, install and launch on your iPhone (first paired one, or MEDITARING_DEVICE)
device: gen
    #!/usr/bin/env bash
    set -euo pipefail
    udid=$({{just_executable()}} _device-udid)
    echo "Building for device $udid…"
    xcodebuild build -project {{project}} -scheme {{scheme}} -configuration Debug \
        -destination "platform=iOS,id=$udid" -derivedDataPath {{derived}} \
        -allowProvisioningUpdates DEVELOPMENT_TEAM={{team}} CODE_SIGN_STYLE=Automatic -quiet
    xcrun devicectl device install app --device "$udid" {{derived}}/Build/Products/Debug-iphoneos/Meditaring.app
    xcrun devicectl device process launch --terminate-existing --device "$udid" {{bundle_id}} \
        || echo "Installed, but couldn't launch it. Unlock your iPhone and open Meditaring."

# List paired iPhones and available simulators
devices:
    xcrun devicectl list devices
    @echo
    xcrun simctl list devices available | grep -E "^--|{{simulator}}"

# Open the project in Xcode
open: gen
    open {{project}}

# Remove build output and the generated project
clean:
    rm -rf {{derived}} {{project}}

[private]
_sim-udid:
    #!/usr/bin/env bash
    set -euo pipefail
    # Prefer a booted simulator with that name, then the one on the newest iOS.
    udid=$(xcrun simctl list devices available -j | jq -r --arg name "{{simulator}}" '
        [.devices | to_entries[] | select(.key | test("iOS")) | .key as $rt
         | .value[] | select(.name == $name) | {udid, state, rt: $rt}] as $all
        | ($all | map(select(.state == "Booted"))) + ($all | sort_by(.rt) | reverse)
        | first | .udid // empty')
    [[ -n "$udid" ]] || { echo "No available simulator named \"{{simulator}}\". Set MEDITARING_SIMULATOR." >&2; exit 1; }
    echo "$udid"

[private]
_device-udid:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ -n "${MEDITARING_DEVICE:-}" ]]; then echo "$MEDITARING_DEVICE"; exit 0; fi
    json=$(mktemp)
    trap 'rm -f "$json"' EXIT
    xcrun devicectl list devices --json-output "$json" >/dev/null
    udid=$(jq -r '[.result.devices[]
        | select(.hardwareProperties.reality == "physical"
                 and .hardwareProperties.platform == "iOS"
                 and .connectionProperties.pairingState == "paired")]
        | first | .hardwareProperties.udid // empty' "$json")
    [[ -n "$udid" ]] || { echo "No paired iPhone found. Connect it by cable or Wi-Fi, unlock it, and trust this Mac." >&2; exit 1; }
    echo "$udid"
