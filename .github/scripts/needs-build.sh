#!/usr/bin/env bash
# Decides whether a CI run has anything to build and test, and writes `code=true` or
# `code=false` to $GITHUB_OUTPUT. The jobs always run and report (branch protection
# requires their checks); with `code=false` they skip their work and pass in seconds.
#
# Nothing to build: a draft pull request (it runs again when marked ready), or a change
# that touches only prose nothing reads: docs/ outside docs/reference/ (tests read that),
# Markdown files at the repository root, LICENSE and the GitHub templates. Anything
# else, and any doubt (an API error, too many files to list, a manual run), builds.
set -uo pipefail

decide() {
  echo "code=$1" >> "$GITHUB_OUTPUT"
  echo "build and test: $1 ($2)"
  exit 0
}

[ "${DRAFT:-}" = "true" ] && decide false "draft pull request"

case "${EVENT:-}" in
  pull_request)
    files=$(gh api --paginate "repos/$GITHUB_REPOSITORY/pulls/$PR/files" --jq '.[].filename') ||
      decide true "could not list the pull request's files"
    limit=3000 ;;
  push)
    files=$(gh api "repos/$GITHUB_REPOSITORY/compare/$BEFORE...$SHA" --jq '.files[].filename') ||
      decide true "could not compare with the previous commit"
    limit=300 ;;
  *) decide true "$EVENT runs everything" ;;
esac

[ -n "$files" ] || decide true "no files listed"
[ "$(wc -l <<<"$files")" -lt "$limit" ] || decide true "too many files to judge"

prose='^(docs/|[^/]+\.md$|LICENSE$|\.github/(ISSUE_TEMPLATE/|PULL_REQUEST_TEMPLATE\.md$|CODEOWNERS$))'
code=$( { grep -vE "$prose" <<<"$files"; grep -E '^docs/reference/' <<<"$files"; } || true)
[ -n "$code" ] && decide true "code changed: $(head -1 <<<"$code")"
decide false "only prose changed"
