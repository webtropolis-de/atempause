#!/bin/bash
set -euo pipefail

project_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
scratch_dir="$project_dir/.build/tests"
cache_dir="$project_dir/.build/test-cache"
module_cache_dir="$scratch_dir/module-cache"

# The standalone Command Line Tools work independently of Xcode's first-run setup.
clt_dir="/Library/Developer/CommandLineTools"
xcode_dir="$(/usr/bin/xcode-select -p)"
if [[ ! -x "$xcode_dir/Platforms/MacOSX.platform/Developer/Library/Xcode/Agents/xctest" ]]; then
    xcode_dir="/Applications/Xcode.app/Contents/Developer"
fi

frameworks_dir="$xcode_dir/Platforms/MacOSX.platform/Developer/Library/Frameworks"
test_support_dir="$xcode_dir/Platforms/MacOSX.platform/Developer/usr/lib"
macro_plugins_dir="$test_support_dir/swift/host/plugins"
xctest_bin="$xcode_dir/Platforms/MacOSX.platform/Developer/Library/Xcode/Agents/xctest"

if [[ ! -x "$xctest_bin" || ! -d "$frameworks_dir/XCTest.framework" || ! -d "$test_support_dir/XCTest.swiftmodule" ]]; then
    printf '%s\n' 'Für die XCTest-Tests wird eine vollständige Xcode-Installation benötigt.' >&2
    exit 1
fi

if [[ -x "$clt_dir/usr/bin/swift" ]]; then
    export DEVELOPER_DIR="$clt_dir"
    swift_bin="$clt_dir/usr/bin/swift"
else
    export DEVELOPER_DIR="$xcode_dir"
    swift_bin="$xcode_dir/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift"
fi
export CLANG_MODULE_CACHE_PATH="$module_cache_dir"
export SWIFT_MODULECACHE_PATH="$module_cache_dir"

mkdir -p "$scratch_dir" "$cache_dir" "$module_cache_dir" "$cache_dir/configuration" "$cache_dir/security"

# Explicit XCTest search paths are necessary when compiling with standalone CLT.
package_args=(
    --package-path "$project_dir"
    --scratch-path "$scratch_dir"
    --cache-path "$cache_dir"
    --config-path "$cache_dir/configuration"
    --security-path "$cache_dir/security"
    --build-system native
    --disable-sandbox
    -Xswiftc -F -Xswiftc "$frameworks_dir"
    -Xswiftc -I -Xswiftc "$test_support_dir"
    -Xlinker -rpath -Xlinker "$frameworks_dir"
    -Xlinker -rpath -Xlinker "$test_support_dir"
    -Xlinker "-L$test_support_dir"
)
if [[ -d "$macro_plugins_dir" ]]; then
    package_args+=(-Xswiftc -plugin-path -Xswiftc "$macro_plugins_dir")
fi

"$swift_bin" build "${package_args[@]}" --build-tests
bin_dir="$("$swift_bin" build "${package_args[@]}" --show-bin-path)"

shopt -s nullglob
test_bundles=("$bin_dir"/*.xctest)
if [[ ${#test_bundles[@]} -ne 1 ]]; then
    printf '%s\n' "Erwartet wurde genau ein XCTest-Bundle unter $bin_dir." >&2
    exit 1
fi

# CLT's SwiftPM can exit successfully without executing XCTest. Run the bundle
# directly, preserve its exit code via pipefail, and reject an empty test suite.
test_log="$scratch_dir/xctest.log"
"$xctest_bin" "${test_bundles[0]}" 2>&1 | tee "$test_log"
if ! /usr/bin/grep -Eq 'Executed [1-9][0-9]* tests?, with 0 failures' "$test_log"; then
    printf '%s\n' 'XCTest hat keine erfolgreich ausgeführten Tests bestätigt.' >&2
    exit 1
fi
