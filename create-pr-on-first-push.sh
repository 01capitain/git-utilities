#!/bin/bash

# Cross-platform URL opener
_open_url() {
  if command -v open >/dev/null 2>&1; then
    open "$1"           # macOS
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$1"       # Linux
  else
    printf '\nOpen this URL:\n%s\n' "$1"
  fi
}

# Git wrapper: opens PR only on first push
git() {
  if [[ "$1" == "push" ]]; then
    local output status
    output=$(command git push "${@:2}" 2>&1)
    status=$?
    printf '%s\n' "$output"

    if [[ $status -eq 0 ]] && echo "$output" | grep -q '\[new branch\]'; then
      local pr_url
      pr_url=$(echo "$output" | grep -oE 'https://github\.com/[^ ]+/pull/new/[^ ]+' | head -n1)

      if [[ -z "$pr_url" ]]; then
        local slug branch
        slug=$(command git config --get remote.origin.url \
          | sed -E 's#(git@github\.com:|https?://github\.com/)##; s/\.git$//')
        branch=$(command git rev-parse --abbrev-ref HEAD)
        pr_url="https://github.com/${slug}/pull/new/${branch}"
      fi

      if command -v gh >/dev/null 2>&1; then
        if ! gh pr view >/dev/null 2>&1; then
          gh pr create --fill --web
        fi
      else
        _open_url "$pr_url"
      fi
    fi

    return $status
  else
    command git "$@"
  fi
}