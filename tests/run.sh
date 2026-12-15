#!/bin/bash
# Syntax-checks every script, then runs the logic tests with the Luau CLI (brew install luau).
set -e
cd "$(dirname "$0")/.."

for file in src/*/*.luau; do
	luau-compile --null "$file" > /dev/null
done
echo "All scripts compile."

mkdir -p tests/generated
cat tests/roblox_stubs.luau src/ReplicatedStorage/GearCatalog.luau > tests/generated/GearCatalog.luau
cat tests/roblox_stubs.luau src/ReplicatedStorage/GameConfig.luau > tests/generated/GameConfig.luau
luau tests/logic.spec.luau
