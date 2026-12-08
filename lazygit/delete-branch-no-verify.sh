#!/bin/sh
# Delete a branch on its remote and locally without running git hooks, for
# lazygit's Ctrl+D. With a worktree path, also remove that worktree.
#
# Usage: delete-branch-no-verify.sh warnings|delete <branch> [worktree-path]
#   warnings  print the text for lazygit's confirm popup, as one line: what will
#             be deleted, or what would be lost, or why the delete can't run
#   delete    delete the remote branch, then the worktree, then the local branch
#
# <branch> is empty for a worktree on a detached HEAD: only the worktree goes.
#
# The remote branch goes first, so a delete that fails part-way can be retried:
# a remote branch that no longer exists, or a branch with no remote, counts as
# deleted. If the remote can't be reached, nothing is deleted.
set -eu

usage() {
  echo "Usage: $0 warnings|delete <branch> [worktree-path]" >&2
  exit 2
}

fail() {
  echo "$1" >&2
  exit 1
}

mode=${1:-}
branch=${2:-}
worktree=${3:-}
[ -n "$mode" ] || usage
[ -n "$branch" ] || [ -n "$worktree" ] || usage

# Git's messages are matched below, so keep them in English. No credential
# prompts: lazygit gives these commands no terminal to answer them in.
export LC_ALL=C GIT_TERMINAL_PROMPT=0

# The branch's upstream, if it has one on a configured remote.
upstream_remote=""
upstream_branch=""
if [ -n "$branch" ]; then
  upstream_remote=$(git config --get "branch.$branch.remote" || true)
  upstream_ref=$(git config --get "branch.$branch.merge" || true)
  upstream_branch=${upstream_ref#refs/heads/}
  if [ "$upstream_remote" = "." ] || [ -z "$upstream_ref" ] ||
    ! git remote get-url "$upstream_remote" >/dev/null 2>&1; then
    upstream_remote=""
  fi
fi
upstream="$upstream_remote/$upstream_branch"

# A path with symlinks resolved (/tmp vs /private/tmp), for comparing paths.
physical_path() {
  (cd "$1" 2>/dev/null && pwd -P) || printf '%s\n' "$1"
}

# Why the delete can't run at all; prints nothing when it can.
blocked_reason() {
  main_worktree=$(physical_path "$(git worktree list --porcelain |
    awk '/^worktree / { print substr($0, 10); exit }')")

  if [ -n "$worktree" ]; then
    target=$(physical_path "$worktree")
    if [ "$target" = "$main_worktree" ]; then
      echo "this is the main worktree"
    elif [ "$target" = "$(physical_path "$(git rev-parse --show-toplevel)")" ]; then
      echo "lazygit is open in this worktree; open lazygit in another one first"
    fi
    return 0
  fi

  checked_out_at=$(git worktree list --porcelain | awk -v ref="branch refs/heads/$branch" '
    /^worktree / { path = substr($0, 10) }
    $0 == ref { print path }')
  if [ -z "$checked_out_at" ]; then
    return 0
  elif [ "$(physical_path "$checked_out_at")" = "$main_worktree" ]; then
    echo "$branch is checked out in the main worktree; check out another branch first"
  else
    echo "$branch is checked out in the worktree at $checked_out_at; delete it from the worktrees panel"
  fi
}

# True when git's error output in $1 says the remote repository doesn't exist,
# as opposed to the network, ssh or credentials failing. (GitHub also answers
# "Repository not found" when you lack access to a private repository.)
repository_missing() {
  printf '%s\n' "$1" | grep -q -i \
    -e 'does not appear to be a git repository' \
    -e 'repository not found' \
    -e "repository '.*' not found"
}

# Asks the remote, now, about the upstream branch. Sets remote_state to:
#   none         the branch has no upstream on a configured remote
#   missing      the remote's repository doesn't exist
#   gone         the remote branch doesn't exist
#   exists       the remote branch exists; remote_sha is its commit
#   unreachable  the remote didn't answer; remote_error says why
probe_remote() {
  remote_state=none
  remote_sha=""
  remote_error=""
  [ -n "$upstream_remote" ] || return 0

  if probe_output=$(git ls-remote --heads "$upstream_remote" "refs/heads/$upstream_branch" 2>&1); then
    remote_sha=$(printf '%s\n' "$probe_output" |
      awk -v ref="refs/heads/$upstream_branch" '$2 == ref { print $1 }')
    if [ -n "$remote_sha" ]; then remote_state=exists; else remote_state=gone; fi
  elif repository_missing "$probe_output"; then
    remote_state=missing
  else
    remote_state=unreachable
    remote_error=$(printf '%s\n' "$probe_output" | grep -v '^$' | head -n 1)
  fi
}

# The main branches that exist here, local and remote (as of the last fetch).
main_refs() {
  git for-each-ref --format='%(refname)' \
    refs/heads/main refs/heads/master 'refs/remotes/*/main' 'refs/remotes/*/master'
}

# True when the whole change of branch $1 landed on $2 as one commit (a squash
# merge): the patch-id of the branch's diff from the merge base matches one of
# the commits on $2 since then. Reads only; writes nothing to the repo.
squash_merged() {
  squash_base=$(git merge-base "$2" "$1") || return 1
  squash_id=$(git -c diff.noprefix=false diff --no-ext-diff "$squash_base" "$1" |
    git patch-id --stable | cut -d' ' -f1)
  # A branch with no net change has nothing to match.
  [ -n "$squash_id" ] || return 1
  git -c diff.noprefix=false log --no-ext-diff -p "$squash_base..$2" |
    git patch-id --stable | cut -d' ' -f1 | grep -qx "$squash_id"
}

# Number of commits on the branch that no main branch has, 0 when the branch was
# squash-merged into one. Prints nothing when there is no main branch to compare.
unmerged_count() {
  mains=$(main_refs)
  [ -n "$mains" ] || return 0
  # shellcheck disable=SC2086
  count=$(git rev-list --count "refs/heads/$branch" --not $mains)
  if [ "$count" -gt 0 ]; then
    for main in $mains; do
      if squash_merged "refs/heads/$branch" "$main"; then
        count=0
        break
      fi
    done
  fi
  echo "$count"
}

# Exit status 0 when `git diff` in the worktree finds no changes, 1 when it
# does, 2 when it fails.
worktree_diff() {
  if git -C "$worktree" diff --no-ext-diff --quiet "$@"; then
    return 0
  elif [ $? -eq 1 ]; then
    return 1
  fi
  return 2
}

# Sentences about what removing the worktree would lose. Ignored files (build
# output, node_modules, local env files) are lost too but not reported: every
# worktree has some, so the warning would always show.
worktree_warnings() {
  [ -d "$worktree" ] || return 0
  if ! git -C "$worktree" rev-parse --git-dir >/dev/null 2>&1; then
    printf "Can't read the worktree's status; everything in it will be deleted. "
    return 0
  fi
  worktree_diff --cached && staged=0 || staged=$?
  worktree_diff && unstaged=0 || unstaged=$?
  if [ "$staged" -eq 2 ] || [ "$unstaged" -eq 2 ]; then
    printf "Can't read the worktree's changes; they will be deleted. "
  else
    [ "$staged" -eq 0 ] || printf 'The worktree has staged changes. '
    [ "$unstaged" -eq 0 ] || printf 'The worktree has unstaged changes. '
  fi
  if ! untracked=$(git -C "$worktree" ls-files --others --exclude-standard); then
    printf "Can't list the worktree's untracked files; they will be deleted. "
  elif [ -n "$untracked" ]; then
    printf 'The worktree has untracked files. '
  fi
}

# Sentences about commits the delete would lose.
commit_warnings() {
  count=$(unmerged_count)
  if [ -n "$count" ] && [ "$count" -gt 0 ]; then
    printf '%s commit(s) on %s are not merged into main. ' "$count" "$branch"
  fi

  [ "$remote_state" = exists ] || return 0
  if git cat-file -e "$remote_sha^{commit}" 2>/dev/null; then
    count=$(git rev-list --count "refs/heads/$branch" --not "$remote_sha")
    [ "$count" -eq 0 ] || printf '%s commit(s) on %s are not pushed to %s. ' "$count" "$branch" "$upstream"
    # shellcheck disable=SC2046
    count=$(git rev-list --count "$remote_sha" --not "refs/heads/$branch" $(main_refs))
    [ "$count" -eq 0 ] || printf '%s has %s commit(s) that are not on %s or main. ' "$upstream" "$count" "$branch"
  else
    printf '%s has commits you have not fetched. ' "$upstream"
  fi
}

warnings() {
  reason=$(blocked_reason)
  if [ -n "$reason" ]; then
    echo "Can't delete: $reason."
    return 0
  fi

  probe_remote
  if [ "$remote_state" = unreachable ]; then
    echo "Can't reach $upstream_remote, so nothing can be deleted: $remote_error"
    return 0
  fi

  lost=""
  [ -z "$branch" ] || lost=$(commit_warnings)
  [ -z "$worktree" ] || lost="$lost$(worktree_warnings)"

  if [ -n "$lost" ]; then
    echo "${lost}Delete anyway?"
    return 0
  fi

  case $remote_state in
    exists) where="locally and on $upstream_remote" ;;
    missing) where="locally ($upstream_remote's repository doesn't exist)" ;;
    *) where="locally (no remote branch)" ;;
  esac
  if [ -z "$branch" ]; then
    echo "Remove the worktree at $worktree?"
  elif [ -n "$worktree" ]; then
    echo "Remove the worktree at $worktree and delete $branch $where?"
  else
    echo "Delete $branch $where?"
  fi
}

delete() {
  reason=$(blocked_reason)
  [ -z "$reason" ] || fail "Can't delete: $reason."

  if [ -n "$upstream_remote" ]; then
    if push_output=$(git push --no-verify "$upstream_remote" --delete "$upstream_branch" 2>&1); then
      echo "$push_output"
    elif printf '%s\n' "$push_output" | grep -q "remote ref does not exist"; then
      echo "$upstream was already deleted on the remote."
      # Drop the stale tracking ref, if one is left.
      git update-ref -d "refs/remotes/$upstream" 2>/dev/null || true
    elif repository_missing "$push_output"; then
      echo "$upstream_remote's repository doesn't exist; nothing to delete there."
    else
      fail "$push_output
Couldn't delete $upstream; nothing was deleted."
    fi
  elif [ -n "$branch" ]; then
    echo "$branch has no remote branch."
  fi

  if [ -n "$worktree" ]; then
    if [ -d "$worktree" ]; then
      # --force: the confirm popup already reported any changes it discards.
      git worktree remove --force "$worktree"
    else
      git worktree prune
    fi
    echo "Removed the worktree at $worktree."
  fi

  [ -z "$branch" ] || git branch -D "$branch"
}

case $mode in
  warnings) warnings ;;
  delete) delete ;;
  *) usage ;;
esac
