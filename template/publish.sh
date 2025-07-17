#!/usr/bin/env bash
set -euo pipefail

echo "Logging into xtp"
xtp auth login

echo "Pushing servlet to xtp"
xtp plugin push

echo ""
echo "Getting an mcp.run session to publish"
echo ""
echo "Hitting [Enter] will open the browser and authenticate to mcp.run..."
echo ""

output=$(npx --yes -p @dylibso/mcpx@latest gen-session)

MCP_RUN_SESSION_ID=$(echo "$output" | grep "Session:" | cut -d' ' -f2)

SERVLET_NAME=$(grep -o '"name": *"[^"]*"' registration.json | sed 's/"name": *"\([^"]*\)"/\1/')

echo "Checking if servlet exists"
response=$(curl -s -w "%{http_code}" "https://www.mcp.run/api/servlets/~/$SERVLET_NAME" \
  -H "Accept: */*" \
  -H "Cookie: sessionId=$MCP_RUN_SESSION_ID")

http_code=${response: -3}
tmp_file=$(mktemp)
jq 'del(.name)' registration.json > "$tmp_file"

if [ "$http_code" = "404" ]; then
  echo "Registering servlet"
  response=$(curl -s -w "%{http_code}" -X POST \
    "https://www.mcp.run/api/servlets" \
    -H "Accept: */*" \
    -H "content-type: application/json" \
    -H "Cookie: sessionId=$MCP_RUN_SESSION_ID" \
    --data "@registration.json")
  
  status_code=${response: -3}
  
  if [[ ! "$status_code" =~ ^2[0-9][0-9]$ ]]; then
    echo "Error registering servlet. Status code: $status_code"
    echo "Response: $response"
    rm "$tmp_file"
    exit 1
  fi
else
  echo "Updating servlet"
  response=$(curl -s -w "%{http_code}" -X PATCH \
    "https://www.mcp.run/api/servlets/~/$SERVLET_NAME" \
    -H "Accept: */*" \
    -H "content-type: application/json" \
    -H "Cookie: sessionId=$MCP_RUN_SESSION_ID" \
    --data "@$tmp_file")
  
  status_code=${response: -3}
  
  if [[ ! "$status_code" =~ ^2[0-9][0-9]$ ]]; then
    echo "Error updating servlet. Status code: $status_code"
    echo "Response: $response"
    rm "$tmp_file"
    exit 1
  fi
fi

rm "$tmp_file"

echo ""
echo "🎉 Server published successfully!"
echo "📡 Server URL: https://www.mcp.run/~/$SERVLET_NAME"