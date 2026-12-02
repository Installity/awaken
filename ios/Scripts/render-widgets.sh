#!/usr/bin/env bash
set -euo pipefail

ios_dir=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "${1:?Pass an output directory}"
output=$(cd "$1" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir "$work/Sources"
cp "$ios_dir"/AwakenWidgets/Views/*.swift "$work/Sources/"
cp "$ios_dir/Scripts/RenderWidgets.swift" "$work/Sources/"
ln -s "$ios_dir/AwakenCore" "$work/AwakenCore"
cat > "$work/Package.swift" <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RenderWidgets",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "AwakenCore")],
    targets: [
        .executableTarget(
            name: "RenderWidgets",
            dependencies: [.product(name: "AwakenCore", package: "AwakenCore")],
            path: "Sources"
        )
    ]
)
SWIFT
swift run --package-path "$work" RenderWidgets "$output"
