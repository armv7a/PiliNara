#!/usr/bin/env bash
set -euo pipefail

git fetch --no-tags "https://github.com/$UPSTREAM.git" "refs/tags/$TAG"
[[ $(git rev-parse 'FETCH_HEAD^{commit}') == "$UPSTREAM_SHA" ]] || {
  echo "::error::Upstream tag changed during the run"
  exit 1
}
[[ $(git rev-parse HEAD) == "$GITHUB_SHA" ]]
if [[ "$BASE_SHA" == "$UPSTREAM_SHA" ]]; then exit 0; fi

git merge-base --is-ancestor "$BASE_SHA" "$GITHUB_SHA"
if [[ -n $(git rev-list --merges "$BASE_SHA..$GITHUB_SHA") ]]; then
  echo '::error::Fork history contains merges; replay the changes manually.'
  exit 1
fi

export GIT_COMMITTER_NAME='github-actions[bot]'
export GIT_COMMITTER_EMAIL='41898282+github-actions[bot]@users.noreply.github.com'
GIT_COMMITTER_DATE=$(git show -s --format=%cI "$UPSTREAM_SHA")
export GIT_COMMITTER_DATE
workflow_commit='ci: retain fork workflows during upstream sync'
commits=$(git rev-list --reverse "$BASE_SHA..$GITHUB_SHA")
git switch --detach "$UPSTREAM_SHA"
for commit in $commits; do
  if [[ $(git show -s --format='%ce %s' "$commit") == "$GIT_COMMITTER_EMAIL $workflow_commit" ]]; then
    continue
  fi
  git cherry-pick "$commit"
done

if ! git diff --quiet "$GITHUB_SHA" HEAD -- .github/workflows; then
  git restore --source="$GITHUB_SHA" --staged --worktree -- .github/workflows
  GIT_AUTHOR_NAME="$GIT_COMMITTER_NAME" GIT_AUTHOR_EMAIL="$GIT_COMMITTER_EMAIL" \
    GIT_AUTHOR_DATE="$GIT_COMMITTER_DATE" git commit -m "$workflow_commit"
fi
