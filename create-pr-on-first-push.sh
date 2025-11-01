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
    local output exit_code branch remote args retry_args has_upstream_flag non_option_count
    args=("${@:2}")

    output=$(command git push "${args[@]}" 2>&1)
    exit_code=$?
    printf '%s\n' "$output"

    if [[ $exit_code -ne 0 ]] && echo "$output" | grep -q 'has no upstream branch'; then
      branch=$(command git rev-parse --abbrev-ref HEAD)
      remote=$(command git config --get "branch.${branch}.remote" 2>/dev/null)

      if [[ -z "$remote" ]]; then
        for arg in "${args[@]}"; do
          if [[ "$arg" != -* ]]; then
            remote="$arg"
            break
          fi
        done
      fi

      if [[ -z "$remote" ]]; then
        local remote_list
        remote_list=$(command git remote 2>/dev/null)
        if [[ -n "$remote_list" ]]; then
          if echo "$remote_list" | grep -qx 'origin'; then
            remote="origin"
          else
            remote=$(echo "$remote_list" | head -n1)
          fi
        fi
      fi

      if [[ -z "$branch" || -z "$remote" ]]; then
        printf '\nUnable to determine remote/branch for upstream configuration. Please provide them explicitly.\n'
        return $exit_code
      fi

      printf '\nNo upstream found for "%s". Setting upstream to %s/%s...\n' "$branch" "$remote" "$branch"

      retry_args=("${args[@]}")
      has_upstream_flag=0
      for arg in "${retry_args[@]}"; do
        if [[ "$arg" == "--set-upstream" || "$arg" == "-u" ]]; then
          has_upstream_flag=1
          break
        fi
      done
      if [[ $has_upstream_flag -eq 0 ]]; then
        retry_args=("--set-upstream" "${retry_args[@]}")
      fi

      non_option_count=0
      for arg in "${retry_args[@]}"; do
        if [[ "$arg" != -* ]]; then
          ((non_option_count++))
        fi
      done

      if [[ $non_option_count -eq 0 ]]; then
        retry_args+=("$remote")
        non_option_count=1
      fi
      if [[ $non_option_count -eq 1 ]]; then
        retry_args+=("$branch")
      fi

      output=$(command git push "${retry_args[@]}" 2>&1)
      exit_code=$?
      printf '%s\n' "$output"
    fi

    if [[ $exit_code -eq 0 ]] && echo "$output" | grep -q '\[new branch\]'; then
      local pr_url slug remote_url remote_name pr_view_url tree_url
      branch=${branch:-$(command git rev-parse --abbrev-ref HEAD)}

      remote_name=$(command git config --get "branch.${branch}.remote" 2>/dev/null)
      if [[ -z "$remote_name" ]]; then
        remote_name="origin"
      fi

      remote_url=$(command git remote get-url "$remote_name" 2>/dev/null)
      slug=""
      if [[ -n "$remote_url" ]]; then
        slug=$(echo "$remote_url" | sed -E 's#(git@github\.com:|https?://github\.com/)##; s/\.git$//')
      fi

      pr_url=$(echo "$output" | grep -oE 'https://github\.com/[^ ]+/pull/new/[^ ]+' | head -n1)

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
