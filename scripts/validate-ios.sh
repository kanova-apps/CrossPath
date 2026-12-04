
#!/usr/bin/env bash

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

project=CrossPath/CrossPath.xcodeproj

# Validate Xcode project format
if [[ ! -f "$project/project.pbxproj" && \
      ! -f "$project/project.xcproj" ]]; then
    echo "Invalid Xcode project: $project" >&2
    exit 1
fi

echo "Xcode project validated."

# Display Xcode version
xcodebuild -version

# Find an available iPhone simulator
simulator=$(xcrun simctl list devices available -j | python3 -c '
import json
import sys

devices = json.load(sys.stdin)["devices"]

print(next(
    (
        device["udid"]
        for runtime in sorted(devices, reverse=True)
        if "iOS" in runtime
        for device in devices[runtime]
        if device["name"].startswith("iPhone")
        and device.get("isAvailable")
    ),
    ""
))
')

if [[ -z "$simulator" ]]; then
    echo "No available iPhone simulator." >&2
    exit 1
fi

echo "Selected simulator: $simulator"

# Prepare test results directory
mkdir -p .ci-results

result=".ci-results/UnitTests-$(date +%s).xcresult"

# Run Debug unit tests
echo "Running Debug unit tests..."

xcodebuild \
    -project "$project" \
    -scheme CrossPath \
    -configuration Debug \
    -destination "platform=iOS Simulator,id=$simulator" \
    -only-testing:CrossPathTests \
    -parallel-testing-enabled NO \
    -resultBundlePath "$result" \
    CROSSPATH_SUPABASE_HOST= \
    CROSSPATH_SUPABASE_KEY= \
    test

# Exercise the actual TestFlight configuration without live backend credentials.
beta_result=".ci-results/BetaUnitTests-$(date +%s).xcresult"
echo "Running Beta unit tests..."
xcodebuild \
    -project "$project" \
    -scheme CrossPath-Beta \
    -configuration Beta \
    -destination "platform=iOS Simulator,id=$simulator" \
    -only-testing:CrossPathTests \
    -parallel-testing-enabled NO \
    -resultBundlePath "$beta_result" \
    CROSSPATH_SUPABASE_HOST= \
    CROSSPATH_SUPABASE_KEY= \
    CROSSPATH_SAFETY_KEY= \
    test

# Validate Release simulator build
echo "Building Release configuration..."

xcodebuild \
    -project "$project" \
    -scheme CrossPath \
    -configuration Release \
    -destination 'generic/platform=iOS Simulator' \
    CODE_SIGNING_ALLOWED=NO \
    CROSSPATH_SUPABASE_HOST= \
    CROSSPATH_SUPABASE_KEY= \
    build

# Validate Release physical-device build
echo "Building Release configuration for iOS devices..."

xcodebuild \
    -project "$project" \
    -scheme CrossPath \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    CODE_SIGNING_ALLOWED=NO \
    CROSSPATH_SUPABASE_HOST= \
    CROSSPATH_SUPABASE_KEY= \
    build

echo "========================================"
echo "CrossPath validation completed successfully."
echo "Debug test results: $result"
echo "Beta test results: $beta_result"
echo "========================================"

