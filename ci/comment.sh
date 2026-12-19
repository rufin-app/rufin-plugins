#!/usr/bin/env bash
# ci/comment.sh PR FILE: says FILE on pull request PR, in place of what the check said before.
set -euo pipefail
pr=$1 file=$2
repository=$GITHUB_REPOSITORY
earlier=$(gh api "repos/$repository/issues/$pr/comments" --paginate \
  --jq '.[] | select(.user.login == "github-actions[bot]" and (.body | startswith("<!-- plugin-check -->"))) | .id' | head -n1)
if [ -n "$earlier" ]; then
  gh api --method PATCH "repos/$repository/issues/comments/$earlier" -F "body=@$file" >/dev/null
else
  gh api --method POST "repos/$repository/issues/$pr/comments" -F "body=@$file" >/dev/null
fi
