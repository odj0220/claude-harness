#!/usr/bin/env bash
# 하네스를 쓰는 레포(.github/workflows/claude-review.yml 이 있는 레포)에서
# 기본 브랜치에 직접 커밋·push하는 것을 막는다. PR 흐름(/harness:start-pr)을 쓰게 한다.
input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)
case "$cmd" in
  *"git commit"*|*"git push"*|*"git -C"*commit*|*"git -C"*push*) ;;
  *) exit 0 ;;
esac

cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null
top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$top/.github/workflows/claude-review.yml" ] || exit 0

# 명시적 우회: 사용자가 허락한 경우 명령 앞에 HARNESS_ALLOW_MAIN=1 을 붙인다.
case "$cmd" in *HARNESS_ALLOW_MAIN=1*) exit 0 ;; esac

branch=$(git branch --show-current 2>/dev/null)
default=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')
[ -z "$default" ] && default=main

targets_default=0
[ "$branch" = "$default" ] && targets_default=1
# 다른 브랜치에서 기본 브랜치로 미는 경우 (예: push origin <기본>, HEAD:<기본>).
# git push 명령 조각(다음 &&, ||, ;, |, 줄바꿈 전까지)의 인자만 본다.
# 같은 명령줄의 "gh pr create --base <기본>" 같은 다른 명령은 무시한다.
push_parts=$(printf '%s\n' "$cmd" | sed -E 's/(&&|\|\||;|\|)/\n/g' | grep -E 'git( -C [^ ]+)? push' || true)
if [ -n "$push_parts" ]; then
  while IFS= read -r part; do
    for tok in $part; do
      case "$tok" in "$default"|*":$default"|"refs/heads/$default"|*":refs/heads/$default") targets_default=1 ;; esac
    done
  done <<< "$push_parts"
fi
[ $targets_default -eq 1 ] || exit 0

# 원격에 기본 브랜치가 아직 없으면(빈 레포 첫 push) 허용
git rev-parse --verify -q "refs/remotes/origin/$default" >/dev/null || exit 0

{
  echo "[harness] 기본 브랜치($default)에 직접 커밋·push하지 않습니다."
  echo "/harness:start-pr 로 브랜치와 PR을 먼저 만들고 그 브랜치에서 작업하세요."
  echo "사용자가 명시적으로 허락했다면 명령 앞에 HARNESS_ALLOW_MAIN=1 을 붙여 다시 실행하세요."
} >&2
exit 2
