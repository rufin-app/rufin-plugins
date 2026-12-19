#!/usr/bin/env bash
# ci/publish.sh FOLDER PATH MESSAGE: makes PATH on the gh-pages branch, which GitHub Pages serves,
# hold what FOLDER holds and nothing else; an empty FOLDER removes PATH. PATH . is the root,
# where the pull requests' previews under pr/ stay. Tried again when another run published first.
set -euo pipefail
folder=$1 path=$2 message=$3
pages=$(mktemp -d)
bot=(-c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com")
for _ in 1 2 3 4 5; do
  rm -rf "$pages" && mkdir -p "$pages"
  git worktree prune
  git branch --quiet --delete --force gh-pages 2>/dev/null || true
  if git ls-remote --exit-code --heads origin gh-pages >/dev/null; then
    git fetch --quiet --depth 1 origin gh-pages
    git worktree add --quiet --force "$pages" FETCH_HEAD
    git -C "$pages" switch --quiet --force-create gh-pages
  else
    git worktree add --quiet --force --orphan -b gh-pages "$pages"
  fi
  if [ "$path" = . ]; then
    find "$pages" -mindepth 1 -maxdepth 1 ! -name .git ! -name pr -exec rm -rf {} +
  else
    rm -rf "${pages:?}/$path"
  fi
  if [ -n "$folder" ]; then
    mkdir -p "$pages/$path"
    cp -R "$folder/." "$pages/$path/"
  fi
  touch "$pages/.nojekyll"
  git -C "$pages" add --all
  if git -C "$pages" diff --cached --quiet; then
    git worktree remove --force "$pages"
    exit 0
  fi
  git -C "$pages" "${bot[@]}" commit --quiet --message "$message"
  if git -C "$pages" push --quiet origin gh-pages; then
    git worktree remove --force "$pages"
    exit 0
  fi
  git worktree remove --force "$pages"
  sleep 5
done
echo "gh-pages kept moving; $path was not published" >&2
exit 1
