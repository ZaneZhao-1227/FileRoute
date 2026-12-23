#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$(uname -s)" != Darwin ]; then echo "需要在 Mac 上运行"; exit 1; fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export MACOSX_DEPLOYMENT_TARGET=13.0
xcrun swiftc -swift-version 5 -parse-as-library -typecheck Sources/*/*.swift
xcrun swiftc -swift-version 5 -parse-as-library \
    Sources/Models/{FolderItem,RouteError}.swift Sources/Folders/FolderStorage.swift \
    Sources/Transfers/{FileSnapshot,FileTransfer}.swift Tests/Regression.swift \
    -o "$tmp/tests"
"$tmp/tests"
xcodebuild -project FileRoute.xcodeproj -target FileRoute -configuration Debug \
    -sdk macosx SYMROOT="$tmp/build" OBJROOT="$tmp/intermediates" \
    CODE_SIGNING_ALLOWED=NO build
