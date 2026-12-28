#!/usr/bin/env bash
set -euo pipefail

# A test-only commit can repeat the emulator check without regenerating the
# signing identity. Only accept artifacts from the exact same app sources.
run=$GITHUB_RUN_ID
if [[ "$FRESH_BUILD" != true ]]; then
  message=$(git log -1 --format=%s)
  [[ "$message" =~ \[android-check:([0-9]+)\] ]]
  run=${BASH_REMATCH[1]}
fi
api="repos/$GITHUB_REPOSITORY/actions"
meta=$(gh api "$api/runs/$run")
jq -e --arg repo "$GITHUB_REPOSITORY" \
  '.head_repository.full_name == $repo and .head_branch == "android-prism"
    and .event == "push" and .path == ".github/workflows/android_prism.yml"' \
  <<< "$meta" >/dev/null
sha=$(jq -er .head_sha <<< "$meta")
[[ "$sha" =~ ^[a-f0-9]{40}$ ]]
git merge-base --is-ancestor "$sha" HEAD
git diff --exit-code --quiet "$sha" HEAD -- android lib assets pubspec.lock pubspec.yaml
artifact=$(gh api "$api/runs/$run/artifacts" --jq \
  '[.artifacts[] | select(.expired == false and (.name | endswith("-universal.apk")))] |
   if length == 1 then .[0] else error("Expected exactly one universal APK") end')
id=$(jq -er .id <<< "$artifact")
file=$(jq -er .name <<< "$artifact")
digest=$(jq -er .digest <<< "$artifact")
[[ "$id" =~ ^[0-9]+$ && "$file" =~ ^PiliNara-Prism-[a-zA-Z0-9.+-]+-universal\.apk$ ]]
[[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]
echo "Testing $file from run $run, source $sha"
gh api "$api/artifacts/$id/zip" > "$file"
echo "${digest#sha256:}  $file" | sha256sum -c -
echo "APK=$file" >> "$GITHUB_ENV"
