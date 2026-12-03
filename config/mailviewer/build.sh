#!/bin/zsh
set -euo pipefail

source_dir=${0:A:h}
destination=${1:-${HOME}/.local/share/nmail/MailViewer.app}
build_dir=$(mktemp -d "${TMPDIR:-/private/tmp}/nmailviewer-build.XXXXXX")
/bin/mkdir -p "$build_dir/MailViewer.app/Contents/MacOS" "$build_dir/clang-cache"

swift_flags=(-O -parse-as-library -target arm64-apple-macos15.0 -module-cache-path "$build_dir/clang-cache")
stray=/Library/Developer/CommandLineTools/usr/include/swift/module.modulemap
if [[ -f $stray ]]; then
  : > "$build_dir/empty.modulemap"
  print -r -- "{ \"version\": 0, \"case-sensitive\": \"false\", \"roots\": [{ \"type\": \"file\", \"name\": \"$stray\", \"external-contents\": \"$build_dir/empty.modulemap\" }] }" > "$build_dir/overlay.yaml"
  swift_flags+=(-vfsoverlay "$build_dir/overlay.yaml" -Xcc -ivfsoverlay -Xcc "$build_dir/overlay.yaml")
fi

/usr/bin/swiftc "${swift_flags[@]}" -framework AppKit -framework WebKit \
  "$source_dir/MailViewer.swift" -o "$build_dir/MailViewer.app/Contents/MacOS/MailViewer"
/bin/cp "$source_dir/Info.plist" "$build_dir/MailViewer.app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$build_dir/MailViewer.app"
/usr/bin/codesign --verify --strict "$build_dir/MailViewer.app"

if [[ ${2:-} == --install ]]; then
  /bin/mkdir -p -- "${destination:h}"
  /usr/bin/ditto "$build_dir/MailViewer.app" "$destination"
  print -r -- "MailViewer installiert: $destination"
else
  print -r -- "Build geprüft: $build_dir/MailViewer.app"
  print -r -- 'Zum Installieren: build.sh <Ziel.app> --install'
fi
