#!/bin/sh
set -e

SCRIPT=$(readlink -f "$0")
SCRIPTPATH=$(dirname "$SCRIPT")
# Test setup
TEST_DIR=$(mktemp -d)
CHECK_CVES_SCRIPT="$SCRIPTPATH/../check_cves.sh"
PACKAGE_LOCK_FILE="$TEST_DIR/package-lock.json"

# Mock package-lock.json with no vulnerabilities
echo "Testing with no vulnerabilities..."
cat > "$PACKAGE_LOCK_FILE" <<EOF
{
  "dependencies": {
    "hello-world-npm": {
      "version": "1.1.1"
    }
  }
}
EOF
(cd "$TEST_DIR" && sh $CHECK_CVES_SCRIPT)
echo "PASS: No vulnerabilities detected."

# Mock package-lock.json with a known critical vulnerability
echo "Testing with a known critical vulnerability..."
cat > "$PACKAGE_LOCK_FILE" <<EOF
{
  "dependencies": {
    "@asyncapi/diff": {
      "version": "0.5.2"
    }
  }
}
EOF

if (cd "$TEST_DIR" && sh $CHECK_CVES_SCRIPT); then
  echo "FAIL: Critical vulnerability not detected."
  exit 1
else
  echo "PASS: Critical vulnerability detected."
fi

# Cleanup
rm -rf "$TEST_DIR"
