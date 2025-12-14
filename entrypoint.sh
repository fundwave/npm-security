#!/bin/sh
set -e

# Load malicious checksums from files
load_checksums() {
    local checksums=""
    for checksum_file in checksums/*.txt; do
        if [ -f "$checksum_file" ]; then
            if [ -n "$checksums" ]; then
                checksums="$checksums|"
            fi
            checksums="$checksums$(tr '\n' '|' < "$checksum_file" | sed 's/|$//')"
        fi
    done
    echo "$checksums"
}

# Load malicious patterns from files
load_patterns() {
    local patterns=""
    for pattern_file in patterns/*.txt; do
        if [ -f "$pattern_file" ]; then
            if [ -n "$patterns" ]; then
                patterns="$patterns|"
            fi
            patterns="$patterns$(tr '\n' '|' < "$pattern_file" | sed 's/|$//')"
        fi
    done
    echo "$patterns"
}

MALICIOUS_HASHES=$(load_checksums)
MALICIOUS_PATTERNS=$(load_patterns)

# Exit codes
EXIT_SUCCESS=0
EXIT_SECURITY_ALERT=1
EXIT_INSTALLATION_ERROR=2

echo "Validating GitHub Token..."

if [ -f /app/.npmrc ] ; then cp /app/.npmrc ~/test/.npmrc; fi
if [ -f /app/package.json ] ; then cp /app/package.json ~/test/package.json; fi
if [ -f /app/package-lock.json ] ; then cp /app/package-lock.json ~/test/package-lock.json; fi
if [ -f /app/.env ] ; then echo ".env file found. Exiting"; exit $EXIT_INSTALLATION_ERROR; fi

# Skip validation if no token provided
if [ -z "${GITHUB_READ_TOKEN}" ]; then
    echo "No GITHUB_READ_TOKEN provided, skipping token validation."
else

    # Fetch GitHub API headers to validate token
    GITHUB_TOKEN_HEADERS=$(wget --server-response --spider \
        --header="Authorization: token ${GITHUB_READ_TOKEN}" \
        https://api.github.com 2>&1)

    if echo "${GITHUB_READ_TOKEN}" | grep -q "^ghs_"; then
        echo "GitHub Actions token detected - skipping read-only scope check. Ensure you're using read scope in the action."
    elif ! echo "$GITHUB_TOKEN_HEADERS" | grep -qi 'x-oauth-scopes:'; then
        echo "ERROR: Cannot determine token scope (may be fine-grained). Only read-only tokens are permitted!"
        exit $EXIT_INSTALLATION_ERROR
    elif echo "$GITHUB_TOKEN_HEADERS" | grep -i 'x-oauth-scopes:' | grep -qi 'write'; then
        echo "ERROR: Token has write access. Only read-only tokens are permitted!"
        exit $EXIT_INSTALLATION_ERROR
    else
        echo "Token validation passed - read-only access confirmed."
    fi
fi

echo "Running npm install..."
npm install || { echo "ERROR: npm install failed!"; exit $EXIT_INSTALLATION_ERROR; }

echo "Checking for critical CVEs..."
/check_cves.sh || { echo "ERROR: Critical CVEs detected!"; exit $EXIT_SECURITY_ALERT; }

echo "Performing integrity checks on JavaScript files..."
SUSPICIOUS_FILES=$(find . -type f -name "*.js" -exec sha256sum {} \; | grep -iE "$MALICIOUS_HASHES" || true)

# Check for malicious patterns in JavaScript files
echo "Performing pattern checks on JavaScript files..."
PATTERN_MATCHES=""
if [ -n "$MALICIOUS_PATTERNS" ]; then
    PATTERN_MATCHES=$(find . -type f -name "*.js" -exec grep -l -E "$MALICIOUS_PATTERNS" {} \; || true)
fi

# Exit if malicious files found
if [ -n "$SUSPICIOUS_FILES" ] || [ -n "$PATTERN_MATCHES" ]; then
    echo "SECURITY ALERT: Malicious content detected!"
    if [ -n "$SUSPICIOUS_FILES" ]; then
        echo "Files with malicious checksums:"
        echo "$SUSPICIOUS_FILES"
    fi
    if [ -n "$PATTERN_MATCHES" ]; then
        echo "Files with malicious patterns:"
        echo "$PATTERN_MATCHES"
    fi
    exit $EXIT_SECURITY_ALERT
fi

exit $EXIT_SUCCESS
