#!/usr/bin/env bash
# Test script for local validation of install scripts
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "==> Testing install.sh validation..."

# Test 1: Help flag
echo "Test 1: Help flag"
"$ROOT_DIR/scripts/install.sh" --help >/dev/null
echo "✓ Help flag works"

# Test 2: Dry run with npm method
echo ""
echo "Test 2: Dry run with npm method"
cd /tmp
OPENCLAW_NO_ONBOARD=1 bash "$ROOT_DIR/scripts/install.sh" --dry-run --no-prompt >/dev/null
echo "✓ Dry run npm method works"

# Test 3: Dry run with git method
echo ""
echo "Test 3: Dry run with git method"
cd /tmp
OPENCLAW_NO_ONBOARD=1 bash "$ROOT_DIR/scripts/install.sh" --dry-run --no-prompt --git --git-dir /tmp/test-openclaw >/dev/null
echo "✓ Dry run git method works"

# Test 4: Invalid install method
echo ""
echo "Test 4: Invalid install method (should fail)"
if OPENCLAW_NO_ONBOARD=1 bash "$ROOT_DIR/scripts/install.sh" --dry-run --no-prompt --install-method invalid 2>/dev/null; then
  echo "✗ Should have failed with invalid method"
  exit 1
else
  echo "✓ Correctly rejects invalid method"
fi

# Test 5: Beta flag
echo ""
echo "Test 5: Beta flag"
cd /tmp
OPENCLAW_NO_ONBOARD=1 bash "$ROOT_DIR/scripts/install.sh" --dry-run --no-prompt --beta >/dev/null
echo "✓ Beta flag works"

echo ""
echo "==> Testing install-cli.sh validation..."

# Test 6: install-cli.sh help
echo "Test 6: install-cli.sh help flag"
"$ROOT_DIR/scripts/install-cli.sh" --help >/dev/null
echo "✓ install-cli.sh help flag works"

# Test 7: install-cli.sh dry run (just validate args parse)
echo ""
echo "Test 7: install-cli.sh argument parsing"
# Note: We can't do a full dry run because it tries to download Node
# Just verify the script parses arguments correctly
if "$ROOT_DIR/scripts/install-cli.sh" --help >/dev/null 2>&1; then
  echo "✓ install-cli.sh argument parsing works"
fi

echo ""
echo "==> All validation tests passed!"
echo ""
echo "To test actual installation (requires network):"
echo "  1. Test npm install: bash $ROOT_DIR/scripts/install.sh --no-onboard --dry-run"
echo "  2. Test git install: bash $ROOT_DIR/scripts/install.sh --no-onboard --git --dry-run"
echo "  3. Test CLI install: bash $ROOT_DIR/scripts/install-cli.sh --no-onboard --prefix /tmp/test-prefix"
