#!/usr/bin/env bash
# Puts a CI run's screenshots on the `screenshots` branch, so they can be seen on GitHub
# (even on a phone) without downloading a zip.
#
# Each source branch gets its own folder, and an index page shows them all, main first.
# The branch holds a single commit that every run rewrites: a run replaces its own folder,
# keeps the others, and drops folders whose branch has been deleted. If two runs finish at
# once, the second push is refused (force-with-lease) and retried on top of the first.
#
# Usage: tools/publish-screenshots.sh <folder of PNGs> <repo URL> <branch> <commit SHA>
set -euo pipefail

src="$(cd "$1" && pwd)"
repo="$2"
branch="$3"
sha="$4"
folder="${branch//\//-}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

bot() {
  git -c user.name="github-actions[bot]" \
      -c user.email="41898282+github-actions[bot]@users.noreply.github.com" "$@"
}

# Branch names as folder names, to tell which folders still have a branch.
live="$(git ls-remote --heads "$repo" | sed 's#.*refs/heads/##' | tr '/' '-')"

for attempt in 1 2 3 4 5; do
  rm -rf "$work/clone" "$work/tree"
  mkdir -p "$work/tree"
  base=""
  if git clone -q --depth 1 -b screenshots "$repo" "$work/clone" 2>/dev/null; then
    base="$(git -C "$work/clone" rev-parse HEAD)"
    for d in "$work/clone"/*/; do
      [ -d "$d" ] || continue
      name="$(basename "$d")"
      [ "$name" = "$folder" ] && continue
      if grep -qxF "$name" <<<"$live"; then cp -R "$d" "$work/tree/$name"; fi
    done
  fi

  mkdir -p "$work/tree/$folder"
  cp "$src"/*.png "$work/tree/$folder/"
  printf '%s\n%s\n' "$branch" "$sha" > "$work/tree/$folder/SOURCE"

  folders=()
  [ -d "$work/tree/main" ] && folders+=(main)
  for d in "$work/tree"/*/; do
    name="$(basename "$d")"
    [ "$name" = main ] || folders+=("$name")
  done
  {
    echo "# Latest screenshots"
    echo
    echo "Taken by the CI workflow in an iPhone simulator: the latest run of each branch."
    echo "This branch is rewritten by every run."
    for name in "${folders[@]}"; do
      b="$(sed -n 1p "$work/tree/$name/SOURCE")"
      s="$(sed -n 2p "$work/tree/$name/SOURCE")"
      echo
      echo "## \`$b\` at ${s:0:7}"
      echo
      for f in "$work/tree/$name"/*.png; do
        n="$(basename "$f")"
        echo "<img src=\"$name/$n\" width=\"240\" alt=\"${n%.png}\">"
      done
    done
  } > "$work/tree/README.md"

  git -C "$work/tree" init -q -b screenshots
  git -C "$work/tree" add -A
  bot -C "$work/tree" commit -q -m "Screenshots of ${sha:0:7} ($branch)"
  # Replace the branch only if it's still what we read (or still absent, when base is empty).
  if git -C "$work/tree" push -q --force-with-lease="refs/heads/screenshots:$base" "$repo" screenshots; then
    echo "Updated the screenshots branch: $folder/"
    exit 0
  fi
  echo "The screenshots branch changed while this run was updating it; trying again ($attempt)"
  sleep $((attempt * 3))
done
echo "Could not update the screenshots branch" >&2
exit 1
