#!/bin/zsh
# Builds DateBar.app into ./build. Pass --install to copy it to /Applications.
set -euo pipefail
cd "${0:A:h}"

for product in DateBar AppIconTool; do
  swift build -c release --product "$product" 2>&1 | grep -v "search path .* not found" || true
done
bins="$(swift build -c release --show-bin-path)"
bin="$bins/DateBar"
[[ -x "$bin" && -x "$bins/AppIconTool" ]] || { echo "build failed" >&2; exit 1; }

app=build/DateBar.app
scripts/assemble-app.sh "$bin" "$bins/AppIconTool" "$app"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x DateBar 2>/dev/null || true
  rm -rf /Applications/DateBar.app
  cp -R "$app" /Applications/
  open /Applications/DateBar.app
  echo "Installed /Applications/DateBar.app"
fi
