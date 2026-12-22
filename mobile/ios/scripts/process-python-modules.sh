#!/bin/bash
# Convert Python .so extension modules to the individual Framework bundles required by iOS.
set -euo pipefail

APP="${1:?Usage: process-python-modules.sh path/to/GarageMobile.app}"
APP="$(cd "$APP" && pwd)"
FRAMEWORKS="$APP/Frameworks"
mkdir -p "$FRAMEWORKS"

cat > "$APP/dylib-Info-template.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleVersion</key><string>1.0</string>
</dict>
</plist>
PLIST

install_dylib() {
  local install_base="$1"
  local full_ext="$2"
  local relative_ext="${full_ext#"$APP/"}"
  local python_ext="${relative_ext#"$install_base"}"
  local module_path="${python_ext%%.*}"
  local full_module_name
  full_module_name="$(printf '%s' "$module_path" | tr '/' '.')"
  local bundle_id
  bundle_id="$(printf '%s.%s' "uk.garagemobile.ios" "$full_module_name" | tr '_' '-')"
  local framework_folder="Frameworks/$full_module_name.framework"
  local framework_path="$APP/$framework_folder"

  mkdir -p "$framework_path"
  cp "$APP/dylib-Info-template.plist" "$framework_path/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleExecutable $full_module_name" "$framework_path/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $bundle_id" "$framework_path/Info.plist"

  mv "$full_ext" "$framework_path/$full_module_name"
  printf '%s\n' "$framework_folder/$full_module_name" > "${full_ext%.so}.fwork"
  printf '%s\n' "${relative_ext%.so}.fwork" > "$framework_path/$full_module_name.origin"
}

process_tree() {
  local install_base="$1"
  local root="$APP/$install_base"
  [ -d "$root" ] || return 0
  while IFS= read -r -d '' full_ext; do
    install_dylib "$install_base" "$full_ext"
  done < <(find "$root" -type f -name '*.so' -print0)
}

process_tree "python/lib/python3.13/lib-dynload/"
process_tree "app/site-packages/"

rm -f "$APP/dylib-Info-template.plist"
echo "Prepared Python extension frameworks:"
find "$FRAMEWORKS" -maxdepth 1 -type d -name '*.framework' -print
