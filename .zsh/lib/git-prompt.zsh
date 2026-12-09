# Vendored from oh-my-zsh lib/git.zsh, converted to an async variant.
# Provides git_prompt_info used by ~/.zsh/gregouz.zsh-theme.
#
# git_prompt_info() never blocks: it prints a cached value (keyed by the
# repo's git dir) and a background job refreshes it via `git status`.
# When the job finishes, a zle fd-watcher updates the cache and calls
# `zle reset-prompt` so the prompt redraws with fresh info. Between
# refreshes the (possibly stale) value is shown instantly.

zmodload zsh/datetime 2>/dev/null  # $EPOCHSECONDS

# Seconds a cached git status stays fresh before a background refresh is spawned.
: "${GIT_PROMPT_ASYNC_TTL:=2}"

typeset -gA _GIT_PROMPT_RESULT   # gitdir -> formatted prompt fragment
typeset -gA _GIT_PROMPT_STAMP    # gitdir -> epoch seconds of last completed job
typeset -gA _GIT_PROMPT_RUNNING  # gitdir -> 1 while its background job is in flight
typeset -gA _GIT_PROMPT_FDS      # fd -> gitdir
typeset -g _GIT_PROMPT_CURDIR="" # git dir of the repo the prompt is in ("" = not in one)

function __git_prompt_git() {
  GIT_OPTIONAL_LOCKS=0 command git "$@"
}

# Walk up from $PWD in pure zsh to find the repo root. Avoids a blocking
# `git rev-parse` on every prompt. .git may be a file (worktree/submodule).
function _git_prompt_gitdir() {
  local dir="$PWD"
  while [[ "$dir" != / ]]; do
    if [[ -e "$dir/.git" ]]; then
      print -r -- "$dir/.git"
      return 0
    fi
    dir="${dir:h}"
  done
  return 1
}

# Runs in a one-shot background subshell (cwd inherited).
# Prints "<gitdir><TAB><stamp><TAB><formatted info>", then "done".
function _git_prompt_collect() {
  local gitdir="$1" stamp="$2" branch dirty
  local -a flags

  if [[ "$(__git_prompt_git config --get oh-my-zsh.hide-info 2>/dev/null)" == 1 ]]; then
    print -r -- "${gitdir}"$'\t'"${stamp}"$'\t'
    print -r -- done
    return 0
  fi

  branch=$(__git_prompt_git symbolic-ref --short HEAD 2>/dev/null) \
    || branch=$(__git_prompt_git describe --tags --exact-match HEAD 2>/dev/null) \
    || branch=$(__git_prompt_git rev-parse --short HEAD 2>/dev/null) \
    || return 0

  if [[ "$(__git_prompt_git config --get oh-my-zsh.hide-dirty)" != 1 ]]; then
    flags=(--porcelain)
    if [[ "${DISABLE_UNTRACKED_FILES_DIRTY:-}" == "true" ]]; then
      flags+=(--untracked-files=no)
    fi
    flags+="--ignore-submodules=${GIT_STATUS_IGNORE_SUBMODULES:-dirty}"
    if [[ -n $(__git_prompt_git status "${flags[@]}" 2>/dev/null | tail -n 1) ]]; then
      dirty="$ZSH_THEME_GIT_PROMPT_DIRTY"
    else
      dirty="$ZSH_THEME_GIT_PROMPT_CLEAN"
    fi
  fi

  print -r -- "${gitdir}"$'\t'"${stamp}"$'\t'"${ZSH_THEME_GIT_PROMPT_PREFIX}${branch//\%/%%}${dirty}${ZSH_THEME_GIT_PROMPT_SUFFIX}"
  print -r -- done
}

# Spawns a background refresh for a repo if the cache is stale and no job
# is already running. The fd-watcher (registered here) delivers results.
function _git_prompt_refresh() {
  local gitdir="$1"
  [[ -n "${_GIT_PROMPT_RUNNING[$gitdir]}" ]] && return 0
  (( EPOCHSECONDS - ${_GIT_PROMPT_STAMP[$gitdir]:-0} < GIT_PROMPT_ASYNC_TTL )) && return 0

  _GIT_PROMPT_RUNNING[$gitdir]=1
  local fd
  exec {fd}< <(_git_prompt_collect "$gitdir" "$EPOCHSECONDS")
  _GIT_PROMPT_FDS[$fd]="$gitdir"
  zle -F "$fd" _git_prompt_handler
}

# Called by zle when the job's pipe is readable (result ready or EOF).
function _git_prompt_handler() {
  local fd="$1" data
  if IFS= read -r -u "$fd" data && [[ "$data" != done ]]; then
    local gitdir="${data%%$'\t'*}" rest="${data#*$'\t'}"
    local stamp="${rest%%$'\t'*}" info="${rest#*$'\t'}"
    _GIT_PROMPT_RESULT[$gitdir]="$info"
    _GIT_PROMPT_STAMP[$gitdir]="$stamp"
    _GIT_PROMPT_RUNNING[$gitdir]=""
    zle reset-prompt
  else
    # EOF or empty result: job exited; keep the (possibly stale) cache
    _GIT_PROMPT_RUNNING[${_GIT_PROMPT_FDS[$fd]}]=""
  fi
  zle -F "$fd"
  exec {fd}<&-
  _GIT_PROMPT_FDS[$fd]=""
}

function git_prompt_info() {
  print -rn -- "${_GIT_PROMPT_RESULT[${_GIT_PROMPT_CURDIR}]:-}"
}

# precmd hook: locate the current repo, then refresh if needed
function _git_prompt_precmd() {
  local gitdir
  if gitdir=$(_git_prompt_gitdir); then
    _GIT_PROMPT_CURDIR="$gitdir"
    _git_prompt_refresh "$gitdir"
  else
    _GIT_PROMPT_CURDIR=""
  fi
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _git_prompt_precmd
