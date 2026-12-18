#!/bin/bash
# Keep previous download URLs intact and verify every mirrored release asset.
set -euo pipefail
releases="${CLIPRAIL_RELEASE_DIR:-}"
if [[ -n "$releases" ]]; then releases="$(cd "$releases" && pwd)"; fi
cd "$(dirname "$0")/.."

mkdir -p build
stage="$(mktemp -d build/.website.XXXXXXXX)"
trap 'rm -rf "$stage"' EXIT
rsync -a --exclude=.DS_Store --exclude=.git --exclude=/files website/ "$stage/"
# Give every revision a distinct path, even on caches that ignore query strings.
# Keep site.js available to visitors who opened an older copy of index.html.
if command -v node >/dev/null; then
  node --input-type=module --check < "$stage/site.js"
fi
digest="$(shasum -a 256 < "$stage/site.js" | cut -c 1-16)"
entry="site-$digest.js"
cp "$stage/site.js" "$stage/$entry"
sed "s/src=\"site[.]js\"/src=\"$entry\"/" website/index.html > "$stage/index.html"
grep -Fq "src=\"$entry\"" "$stage/index.html"
mkdir "$stage/files"

asset() {
  local repo="$1" tag="$2" name="$3" sha="$4" candidate
  local dest="$stage/files/$name"
  if [[ -n "$releases" && -f "$releases/$name" ]]; then
    cp "$releases/$name" "$dest"
  else
    for candidate in ".build/publish-check/github-$name" "../ClipRail-Windows/dist/$name" "build/$name"; do
      if [[ -f "$candidate" ]] && [[ "$(shasum -a 256 < "$candidate" | cut -d ' ' -f 1)" == "$sha" ]]; then
        cp "$candidate" "$dest"
        break
      fi
    done
    if [[ ! -f "$dest" ]]; then
      curl -fsSL --proto '=https' --retry 2 --connect-timeout 10 --max-time 120 \
        "https://github.com/1372484434/$repo/releases/download/$tag/$name" -o "$dest"
    fi
  fi
  printf '%s  %s\n' "$sha" "$name" >> "$stage/files/SHA256SUMS.txt"
}

asset ClipRail v0.1.0 ClipRail-0.1.0.dmg 560339294002beeb92a391bc078a8e9a62c2903158b7ca354690acd95671e38b
asset ClipRail v0.1.0 ClipRail-0.1.0-source.zip 0649436ae9db5e15c5958a84d205244cd40bf78682a5991c510344421375ca7f
asset ClipRail-Windows v0.1.0 ClipRail-Windows-0.1.0.zip bebddb3dfc0f821d30953c5bcd7be8093ea6f8b168fa2a311297f02830fc6efb

asset ClipRail v0.2.0 ClipRail-0.2.0.dmg 52fe5e41bc89dd4af8d75849aabd3b6109ffce118aa40b94425cd3068f37f3f1
asset ClipRail v0.2.0 ClipRail-0.2.0-source.zip 2b2afda3ce6707d03db48ad30c8ad2cc425cb7ec9efe5c488d98cd4b1224ad21
asset ClipRail-Windows v0.2.0 ClipRail-Windows-0.2.0.zip 16c8a3c27e5b600dd45d3cb73c8ae885e051cd5a0232d05be04d847a4b155e3a

(cd "$stage/files" && shasum -a 256 -c SHA256SUMS.txt)
if [[ -L build/website ]]; then echo "Refusing to replace a symlink at build/website" >&2; exit 1; fi
rsync -a --checksum --delete "$stage/" build/website/
echo "Built build/website"
