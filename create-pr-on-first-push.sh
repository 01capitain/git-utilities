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
    local output exit_code
    output=$(command git push "${@:2}" 2>&1)
    exit_code=$?
    printf '%s\n' "$output"

    if [[ $exit_code -eq 0 ]] && echo "$output" | grep -q '\[new branch\]'; then
      local pr_url slug branch tree_url pr_view_url
      pr_url=$(echo "$output" | grep -oE 'https://github\.com/[^ ]+/pull/new/[^ ]+' | head -n1)
      slug=$(command git config --get remote.origin.url 2>/dev/null \
        | sed -E 's#(git@github\.com:|https?://github\.com/)##; s/\.git$//')
      branch=$(command git rev-parse --abbrev-ref HEAD)

      if [[ -z "$pr_url" && -n "$slug" && -n "$branch" ]]; then
        pr_url="https://github.com/${slug}/pull/new/${branch}"
      fi

      if [[ -n "$slug" && -n "$branch" ]]; then
        tree_url="https://github.com/${slug}/tree/${branch}"
        printf '\nBranch "%s" is now available at %s\n' "$branch" "$tree_url"
      else
        printf '\nBranch push completed for "%s".\n' "$branch"
      fi

      if command -v gh >/dev/null 2>&1; then
        if pr_view_url=$(gh pr view --json url --jq '.url' 2>/dev/null); then
          if [[ -n "$pr_view_url" ]]; then
            printf 'Existing pull request: %s\n' "$pr_view_url"
          else
            printf 'Existing pull request detected for this branch.\n'
          fi
        else
          if gh pr create --fill --web; then
            pr_view_url=$(gh pr view --json url --jq '.url' 2>/dev/null)
            if [[ -n "$pr_view_url" ]]; then
              printf 'Pull request created: %s\n' "$pr_view_url"
            else
              printf 'Pull request created. Run `gh pr view --web` to open it.\n'
            fi
          else
            printf 'Failed to create the pull request automatically. You can finish it here: %s\n' "$pr_url"
          fi
        fi
      else
        if [[ -n "$pr_url" ]]; then
          printf 'Open this URL to finish creating your pull request: %s\n' "$pr_url"
          _open_url "$pr_url"
        else
          printf 'Install GitHub CLI (gh) or create the pull request from GitHub.\n'
        fi
      fi
    fi

    return $exit_code
  else
    command git "$@"
  fi
}
