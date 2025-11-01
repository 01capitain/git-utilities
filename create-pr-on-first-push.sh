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
    local branch upstream_ref needs_upstream=0 detection_msg="" upstream_msg="" push_msg="" pr_msg=""
    local remote="" remote_branch="" used_remote="" used_branch=""
    local exit_code output
    local -a args push_args positionals
    local has_upstream_flag=0 inserted_flag=0 positional_count=0

    args=("${@:2}")
    branch=$(command git rev-parse --abbrev-ref HEAD)

    if upstream_ref=$(command git rev-parse --abbrev-ref --symbolic-full-name @{u} 2>/dev/null); then
      local upstream_remote upstream_name
      upstream_remote=${upstream_ref%%/*}
      upstream_name=${upstream_ref#*/}
      used_remote=$upstream_remote
      used_branch=$upstream_name
    else
      needs_upstream=1
      detection_msg="❌ No upstream tracking branch for \"${branch}\"."
    fi

    for arg in "${args[@]}"; do
      if [[ "$arg" == "--set-upstream" || "$arg" == "-u" ]]; then
        has_upstream_flag=1
        break
      fi
    done

    positionals=()
    for arg in "${args[@]}"; do
      if [[ "$arg" != -* ]]; then
        positionals+=("$arg")
      fi
    done
    positional_count=${#positionals[@]}

    remote=${positionals[0]}
    remote_branch=${positionals[1]}

    if [[ $needs_upstream -eq 1 ]]; then
      if [[ -z "$remote" ]]; then
        remote=$(command git config --get "branch.${branch}.remote" 2>/dev/null)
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
      if [[ -z "$remote" ]]; then
        remote="origin"
      fi

      if [[ -z "$remote_branch" ]]; then
        remote_branch="$branch"
      fi

      used_remote="$remote"
      used_branch="$remote_branch"
      upstream_msg="✅ Configured upstream: ${used_remote}/${used_branch}"

      if [[ -n "$detection_msg" ]]; then
        printf '%s\n' "$detection_msg"
      fi

      push_args=()
      inserted_flag=0
      if [[ $has_upstream_flag -eq 0 ]]; then
        for arg in "${args[@]}"; do
          if [[ $inserted_flag -eq 0 && "$arg" != -* ]]; then
            push_args+=("--set-upstream")
            inserted_flag=1
          fi
          push_args+=("$arg")
        done
        if [[ $inserted_flag -eq 0 ]]; then
          push_args+=("--set-upstream")
          inserted_flag=1
        fi
      else
        push_args=("${args[@]}")
      fi

      if [[ $positional_count -eq 0 ]]; then
        push_args+=("$remote" "$remote_branch")
      elif [[ $positional_count -eq 1 ]]; then
        push_args+=("$remote_branch")
      fi
    else
      push_args=("${args[@]}")
      if [[ -z "$used_remote" ]]; then
        if [[ -n "${positionals[0]}" ]]; then
          used_remote="${positionals[0]}"
        else
          used_remote=$(command git config --get "branch.${branch}.remote" 2>/dev/null)
        fi
      fi
      if [[ -z "$used_remote" ]]; then
        used_remote="origin"
      fi
      if [[ -z "$used_branch" ]]; then
        used_branch="$branch"
      fi
    fi

    output=$(command git push "${push_args[@]}" 2>&1)
    exit_code=$?
    printf '%s\n' "$output"

    if [[ $exit_code -ne 0 ]]; then
      if [[ $needs_upstream -eq 1 ]]; then
        upstream_msg="❌ Failed to configure upstream: ${used_remote}/${used_branch}"
        if [[ -z "$detection_msg" ]]; then
          printf '❌ Upstream configuration failed.\n'
        fi
      fi
      if [[ -n "$upstream_msg" ]]; then
        printf '%s\n' "$upstream_msg"
      fi
      printf '❌ git push failed. See details above.\n'
      return $exit_code
    fi

    if [[ -n "$upstream_msg" ]]; then
      printf '%s\n' "$upstream_msg"
    else
      printf '✅ Upstream confirmed: %s/%s\n' "$used_remote" "$used_branch"
    fi

    push_msg=$(printf '✅ Branch "%s" pushed to %s/%s' "$branch" "$used_remote" "$used_branch")
    printf '%s\n' "$push_msg"

    if echo "$output" | grep -q '\[new branch\]'; then
      local pr_url slug remote_url remote_name pr_view_url tree_url

      remote_name=$(command git config --get "branch.${branch}.remote" 2>/dev/null)
      if [[ -z "$remote_name" ]]; then
        remote_name="$used_remote"
      fi

      remote_url=$(command git remote get-url "$remote_name" 2>/dev/null)
      if [[ -n "$remote_url" ]]; then
        slug=$(echo "$remote_url" | sed -E 's#(git@github\.com:|https?://github\.com/)##; s/\.git$//')
      else
        slug=""
      fi

      pr_url=$(echo "$output" | grep -oE 'https://github\.com/[^ ]+/pull/new/[^ ]+' | head -n1)
      if [[ -z "$pr_url" && -n "$slug" ]]; then
        pr_url="https://github.com/${slug}/pull/new/${branch}"
      fi

      if [[ -n "$slug" ]]; then
        tree_url="https://github.com/${slug}/tree/${branch}"
        printf '✅ Branch "%s" is now available at %s\n' "$branch" "$tree_url"
      else
        printf '✅ Branch "%s" is now available on the remote.\n' "$branch"
      fi

      if command -v gh >/dev/null 2>&1; then
        if pr_view_url=$(gh pr view --json url --jq '.url' 2>/dev/null); then
          if [[ -n "$pr_view_url" ]]; then
            pr_msg=$(printf '✅ Pull request already exists: %s' "$pr_view_url")
          else
            pr_msg='✅ Pull request already exists for this branch.'
          fi
        else
          if gh pr create --fill --web; then
            pr_view_url=$(gh pr view --json url --jq '.url' 2>/dev/null)
            if [[ -n "$pr_view_url" ]]; then
              pr_msg=$(printf '✅ Pull request created via GitHub CLI: %s' "$pr_view_url")
            else
              pr_msg='✅ Pull request created via GitHub CLI. Run `gh pr view --web` to open it.'
            fi
          else
            pr_msg=$(printf '❌ GitHub CLI could not create the pull request automatically. Finish it here: %s' "$pr_url")
          fi
        fi
      else
        if [[ -n "$pr_url" ]]; then
          pr_msg=$(printf '❌ Pull request not created automatically. Complete it on GitHub: %s' "$pr_url")
          _open_url "$pr_url"
        else
          pr_msg='❌ Pull request not created automatically. Install GitHub CLI (gh) or create it manually.'
        fi
      fi

      if [[ -n "$pr_msg" ]]; then
        printf '%s\n' "$pr_msg"
      fi
    fi

    return $exit_code
  else
    command git "$@"
  fi
}
