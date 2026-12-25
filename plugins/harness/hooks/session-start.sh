#!/usr/bin/env bash
# 세션 시작 시 현재 브랜치와 docs/진행상황.md를 컨텍스트에 넣는다.
input=$(cat)
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

branch=$(git branch --show-current 2>/dev/null)
echo "[harness] 현재 브랜치: ${branch:-detached}"

f="docs/진행상황.md"
if [ -f "$f" ]; then
  echo "[harness] $f 내용 (이어서 작업할 때 참고):"
  head -c 6000 "$f"
else
  echo "[harness] $f 가 없습니다. 새 레포라면 /harness:harness-init 으로 셋업할 수 있습니다."
fi
exit 0
