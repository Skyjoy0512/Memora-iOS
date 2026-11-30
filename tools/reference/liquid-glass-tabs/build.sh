#!/bin/bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  printf 'Usage: %s <new output directory>\n' "$0" >&2
  exit 64
fi

source_dir="$(cd -- "$(dirname -- "$0")" && pwd -P)"
mkdir -- "$1"
cd -- "$1"
cp -- "$source_dir/ReferenceApp.swift" "$source_dir/Info.plist" \
  "$source_dir/Upstream/Tabs.swift" "$source_dir/Upstream/TabsBar.swift" "$source_dir/Upstream/LICENSE" .

target=TabsReference
project="$PWD/$target.xcodeproj"
xcrun xcodeproj init "$project"
xcrun xcodeproj target add -P "$project" "$target" --product-type application
xcrun xcodeproj target phase add -P "$project" --target "$target" sources
xcrun xcodeproj target phase add -P "$project" --target "$target" resources

for file in ReferenceApp.swift Tabs.swift TabsBar.swift; do
  xcrun xcodeproj group add-file -P "$project" "$file" --group /
  xcrun xcodeproj group include -P "$project" "$file" --group / --target "$target" --phase 1
done
xcrun xcodeproj group add-file -P "$project" LICENSE --group /
xcrun xcodeproj group include -P "$project" LICENSE --group / --target "$target" --phase 2

setting() {
  xcrun xcodeproj setting set -P "$project" --target "$target" "$@"
}

setting PRODUCT_BUNDLE_IDENTIFIER app.memora.development.tabs-reference
setting SDKROOT iphonesimulator
setting SUPPORTED_PLATFORMS iphonesimulator
setting IPHONEOS_DEPLOYMENT_TARGET 26.0
setting TARGETED_DEVICE_FAMILY 1
setting CODE_SIGNING_ALLOWED NO
setting SWIFT_VERSION 6.0
setting SWIFT_ACTIVE_COMPILATION_CONDITIONS DEBUG --config Debug
setting INFOPLIST_FILE Info.plist
xcrun xcodeproj setting set-multi -P "$project" --target "$target" --config Release \
  EXCLUDED_SOURCE_FILE_NAMES Tabs.swift TabsBar.swift

destination='generic/platform=iOS Simulator'
if bitrig -C "$PWD" build -destination "$destination" -scheme "$target" -configuration Debug; then
  exit 0
else
  status=$?
fi

if [[ "$status" -ne 69 && "$status" -ne 78 ]]; then
  exit "$status"
fi

# An external project is not registered in the Bitrig workspace.
xcrun xcodebuild -project "$project" -scheme "$target" -configuration Debug \
  -destination "$destination" -derivedDataPath "$PWD/DerivedData" build
