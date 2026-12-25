#!/usr/bin/env bash
# 하네스를 쓰는 레포(.github/workflows/claude-review.yml 이 있는 레포)에서
# 기본 브랜치에 직접 커밋·push하는 것을 막는다. PR 흐름(/harness:start-pr)을 쓰게 한다.
#
# 명령줄을 조각으로 나눠 `cd`, `git -C`, `git switch`를 따라가며, 실제로 커밋·push하는 레포와 브랜치를 본다.
# 따옴표 안의 글이나 heredoc 본문(커밋 메시지 등)에 있는 "git push"는 명령으로 보지 않는다.
# 실수를 막는 장치다. 스크립트 파일 안의 명령이나 일부러 숨긴 명령까지 막지는 않는다.
input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)
case "$cmd" in
  *git*commit*|*git*push*) ;;
  *) exit 0 ;;
esac
# 명시적 우회: 사용자가 허락한 경우 명령 앞에 HARNESS_ALLOW_MAIN=1 을 붙인다.
case "$cmd" in *HARNESS_ALLOW_MAIN=1*) exit 0 ;; esac

start=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$start" ] || start=$PWD
US=$'\037'

# 한 줄에 명령 하나, 낱말은 US로 나눠 내보낸다. 소괄호는 따로 한 줄이다.
split() {
  awk -v US="$US" '
    function word() { if (has) { line = line (n++ ? US : "") tok; tok = ""; has = 0 } }
    function end() { word(); if (n) print line; line = ""; n = 0 }
    # 셸에 바로 넣는 heredoc은 명령이므로 남기고, 나머지 본문은 버린다.
    stop != "" { t = $0; sub(/^\t+/, "", t); if (t == stop) { stop = ""; next } if (!keep) next }
    { text = text $0 "\n"
      if (stop == "" && match($0, /<<-?[ \t]*["\047\\]?[A-Za-z_][A-Za-z0-9_]*/) && substr($0, RSTART, 3) != "<<<") {
        stop = substr($0, RSTART, RLENGTH); gsub(/[<\-" \t\047\\]/, "", stop)
        keep = ($0 ~ /(^|[ \t;&|(\/])(ba|z)?sh([ \t]+-[a-z]+)*[ \t]*<</)
      } }
    END {
      len = length(text); q = ""
      for (i = 1; i <= len; i++) {
        c = substr(text, i, 1)
        if (q == "\047") { if (c == q) q = ""; else tok = tok (c == "\n" ? " " : c); continue }
        if (c == "\\") { i++; c = substr(text, i, 1); if (c != "\n") { tok = tok c; has = 1 } continue }
        if (q == "\"") { if (c == q) q = ""; else tok = tok (c == "\n" ? " " : c); continue }
        if (c == "\047" || c == "\"") { q = c; has = 1; continue }
        if (c == "#" && !has) { while (i < len && substr(text, i + 1, 1) != "\n") i++; continue }
        if (c == " " || c == "\t") { word(); continue }
        if (c == "(" || c == ")") { end(); print c; continue }
        if (c == "&" && (substr(text, i - 1, 1) == ">" || substr(text, i + 1, 1) == ">")) { tok = tok c; has = 1; continue }
        if (c == ";" || c == "&" || c == "|" || c == "\n") { end(); continue }
        tok = tok c; has = 1
      }
      end()
    }'
}

# 같은 명령줄에서 앞서 정한 변수와 환경 변수, ~ 를 푼다. 풀 수 없으면 실패한다.
expand() {
  local s=$1 out="" name
  case "$s" in "~") s=$HOME ;; "~/"*) s=$HOME/${s#\~/} ;; esac
  while [[ $s =~ ^([^\$]*)\$(\{([A-Za-z_][A-Za-z0-9_]*)\}|([A-Za-z_][A-Za-z0-9_]*))(.*)$ ]]; do
    name=${BASH_REMATCH[3]}${BASH_REMATCH[4]}
    out+=${BASH_REMATCH[1]}
    s=${BASH_REMATCH[5]}
    local kept="set_$name"
    [ "$name" = PWD ] && { out+=$dir; continue; }
    if [ -n "${!kept+x}" ]; then out+=${!kept}; elif [ -n "${!name}" ]; then out+=${!name}; else return 1; fi
  done
  case "$s" in *'$'*|*'`'*|*'*'*) return 1 ;; esac
  REPLY=$out$s
}

# 옮겨 갈 폴더. 풀 수 없으면 처음 폴더로 본다.
moved() {
  if ! expand "$2"; then REPLY=$start; return; fi
  case "$REPLY" in /*) ;; *) REPLY=$1/$REPLY ;; esac
}

block() {
  {
    echo "[harness] 기본 브랜치($1)에 직접 커밋·push하지 않습니다. (레포: $2)"
    echo "/harness:start-pr 로 브랜치와 PR을 먼저 만들고 그 브랜치에서 작업하세요."
    echo "사용자가 명시적으로 허락했다면 명령 앞에 HARNESS_ALLOW_MAIN=1 을 붙여 다시 실행하세요."
  } >&2
  exit 2
}

sims="" # 같은 명령줄에서 옮긴 브랜치. "<레포>US<브랜치>" 줄이고 나중 것이 이긴다.

on_git() {
  local at=$dir sub="" top branch default sim create=0 ref dst refs=0 remote=0 skip=0 target=0
  while [ $# -gt 0 ]; do
    case "$1" in
      -C) moved "$at" "$2"; at=$REPLY; shift ;;
      -c|--git-dir|--work-tree|--namespace) shift ;;
      -*) ;;
      *) sub=$1; shift; break ;;
    esac
    shift
  done
  case "$sub" in commit|push|switch|checkout) ;; *) return ;; esac
  top=$(git -C "$at" rev-parse --show-toplevel 2>/dev/null) || return
  [ -f "$top/.github/workflows/claude-review.yml" ] || return
  default=$(git -C "$top" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')
  [ -n "$default" ] || default=main
  # 원격에 기본 브랜치가 아직 없으면(빈 레포 첫 push) 허용
  git -C "$top" rev-parse --verify -q "refs/remotes/origin/$default" >/dev/null || return
  branch=$(git -C "$top" branch --show-current 2>/dev/null)
  while IFS=$US read -r ref sim; do [ "$ref" = "$top" ] && branch=$sim; done <<< "$sims"

  case "$sub" in
    commit) [ "$branch" = "$default" ] && block "$default" "$top" ;;
    switch|checkout)
      # `checkout main -- 파일`은 브랜치를 옮기지 않는다.
      for ref in "$@"; do [ "$ref" = "--" ] && return; done
      for ref in "$@"; do
        case "$ref" in
          -c|-C|-b|-B|--create|--force-create|--orphan) create=1 ;;
          -*) ;;
          *)
            expand "$ref" && ref=$REPLY
            if [ $create -eq 1 ] || [ "$ref" = "$default" ] || git -C "$top" show-ref -q --verify "refs/heads/$ref"; then sims+=$top$US$ref$'\n'; fi
            return ;;
        esac
      done ;;
    push)
      for ref in "$@"; do
        if [ $skip -eq 1 ]; then skip=0; continue; fi
        case "$ref" in
          -o|--push-option|--receive-pack|--exec) skip=1; continue ;;
          --repo) skip=1; remote=1; continue ;;
          --all|--branches|--mirror) target=1; continue ;;
          [0-9]\>*|\>*|\<*) continue ;;
          -*) continue ;;
        esac
        if [ $remote -eq 0 ]; then remote=1; continue; fi
        refs=1
        expand "$ref" && ref=$REPLY
        dst=${ref#+}; dst=${dst##*:}; dst=${dst#refs/heads/}
        case "$dst" in HEAD|@) dst=$branch ;; esac
        [ "$dst" = "$default" ] && target=1
      done
      [ $refs -eq 0 ] && [ "$branch" = "$default" ] && target=1
      [ $target -eq 1 ] && block "$default" "$top" ;;
  esac
}

walk() {
  local line; local -a w stack=()
  while IFS= read -r line; do
    if [ "$line" = "(" ]; then stack+=("$dir"); continue; fi
    if [ "$line" = ")" ]; then
      if [ ${#stack[@]} -gt 0 ]; then dir=${stack[${#stack[@]}-1]}; unset "stack[${#stack[@]}-1]"; fi
      continue
    fi
    IFS=$US read -r -a w <<< "$line"
    set -- "${w[@]}"
    # 명령 앞에 오는 말과 변수를 지난다.
    while [ $# -gt 0 ]; do
      if [[ $1 =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
        local name=${BASH_REMATCH[1]} value=${BASH_REMATCH[2]}
        if [ $# -eq 1 ]; then if expand "$value"; then printf -v "set_$name" '%s' "$REPLY"; else unset "set_$name"; fi; fi
        shift; continue
      fi
      case "$1" in if|then|elif|else|do|while|until|'!'|'{'|time|command|exec|env|sudo|nohup|export) shift ;; *) break ;; esac
    done
    [ $# -gt 0 ] || continue
    case "${1##*/}" in
      cd|pushd)
        shift
        while [ $# -gt 1 ]; do case "$1" in -*) shift ;; *) break ;; esac; done
        case "$1" in -) dir=$start ;; *) moved "$dir" "${1:-$HOME}"; dir=$REPLY ;; esac ;;
      git) shift; on_git "$@" ;;
      eval) shift; walk < <(printf '%s\n' "$*" | split) ;;
      sh|bash|zsh)
        while [ $# -gt 1 ]; do
          case "$1" in -*c) walk < <(printf '%s\n' "$2" | split); break ;; esac
          shift
        done ;;
    esac
  done
}

dir=$start
walk < <(printf '%s\n' "$cmd" | split)
exit 0
