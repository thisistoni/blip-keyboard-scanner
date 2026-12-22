#!/bin/bash
# Everything that has to pass before code work here counts as done.
set -uo pipefail
cd "$(dirname "$0")/.."
logs=$(mktemp -d "${TMPDIR:-/tmp}/check.XXXXXX")
trap 'rm -rf "$logs"' EXIT
failed=0

# step NAME COMMAND...: run one check and show its output only when it fails.
step() {
  local name="$1" start=$SECONDS
  shift
  if "$@" >"$logs/$name" 2>&1; then
    echo "ok    $name ($((SECONDS - start))s)"
  else
    echo "FAIL  $name ($((SECONDS - start))s)"
    tail -40 "$logs/$name"
    return 1
  fi
}

# swift_test NAME SOURCES...: compile a small test program and run it.
swift_test() {
  local name="$1"
  shift
  xcrun swiftc "$@" -o "$logs/$name.bin" && "$logs/$name.bin"
}

pids=()
step selection swift_test selection App/BarcodeSelectionTracker.swift Tests/BarcodeSelectionTrackerTests.swift & pids+=($!)
step batch swift_test batch Shared/KeyboardSettings.swift Shared/ScanHistory.swift App/BatchScanCollection.swift Tests/BatchScanCollectionTests.swift & pids+=($!)
step insertion swift_test insertion Shared/KeyboardSettings.swift Shared/ScanHistory.swift Shared/BlipCompanyProfile.swift Tests/PendingScanInsertionTests.swift & pids+=($!)
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done

step app xcodebuild -project Blip.xcodeproj -scheme Blip -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath DerivedData -jobs 2 \
  -quiet CODE_SIGNING_ALLOWED=NO build || failed=1
exit $failed
