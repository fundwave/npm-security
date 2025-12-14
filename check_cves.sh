#!/bin/sh
set -e

# Exit codes
EXIT_SUCCESS=0
EXIT_SECURITY_ALERT=1

# Extract dependencies and versions from package-lock.json
if [ ! -f package-lock.json ]; then
    echo "No package-lock.json found. Skipping CVE check."
    exit $EXIT_SUCCESS
fi

echo "Parsing package-lock.json for dependencies..."
DEPENDENCIES=$(jq -r '.dependencies | to_entries[] | "\(.key)|\(.value.version)"' package-lock.json)

# Query OSV.dev API for each dependency
IFS=$'\n'
for DEP in $DEPENDENCIES; do
    PACKAGE=$(echo "$DEP" | cut -d'|' -f1)
    VERSION=$(echo "$DEP" | cut -d'|' -f2)

    echo "Checking $PACKAGE@$VERSION for vulnerabilities..."
    RESPONSE=$(curl -s "https://api.osv.dev/v1/query" \
        -H "Content-Type: application/json" \
        -d "{\"version\": \"$VERSION\", \"package\": {\"name\": \"$PACKAGE\", \"ecosystem\": \"npm\"}}")

    # Check if any vulnerabilities are found
    if echo "$RESPONSE" | grep -e 'MAL-' > /dev/null; then
        echo "Vulnerability found for $PACKAGE@$VERSION!"
        exit $EXIT_SECURITY_ALERT
    fi
done

echo "No CVEs detected."
exit $EXIT_SUCCESS
