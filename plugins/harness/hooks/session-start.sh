#!/usr/bin/env bash
# 세션 시작 시 현재 브랜치, 정리할 브랜치 후보, docs/진행상황.md를 컨텍스트에 넣는다.
input=$(cat)
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

branch=$(git branch --show-current 2>/dev/null)
echo "[harness] 현재 브랜치: ${branch:-detached}"

# 머지됐을 수 있는 로컬 브랜치를 알려 준다. 여기서는 지우지 않는다. 인터넷을 쓰지 않으므로 마지막 fetch 기준이다.
# 후보: 기본 브랜치에 이미 들어 있거나(방금 만든 빈 브랜치는 뺌), 리모트 브랜치가 지워진 것(squash 머지).
default=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')
[ -z "$default" ] && default=main
if [ -f "$(git rev-parse --show-toplevel)/.github/workflows/claude-review.yml" ] && tip=$(git rev-parse -q --verify "refs/remotes/origin/$default"); then
  done_branches=$(
    {
      git for-each-ref --merged "$tip" --format='%(objectname) %(refname:short)' refs/heads | awk -v tip="$tip" '$1 != tip { print $2 }'
      git for-each-ref --format='%(upstream:track) %(refname:short)' refs/heads | awk '$1 == "[gone]" { print $2 }'
    } | grep -vxF "$default" | sort -u | head -20 | paste -sd ' ' -
  )
  [ -n "$done_branches" ] && echo "[harness] 머지됐을 수 있는 로컬 브랜치: $done_branches (작업이 끝났으면 /harness:step-done 의 \"머지 뒤 브랜치 정리\"대로 PR 상태를 확인하고 로컬과 리모트에서 지운다)"
fi

f="docs/진행상황.md"
if [ -f "$f" ]; then
  echo "[harness] $f 내용 (이어서 작업할 때 참고):"
  head -c 6000 "$f"
else
  echo "[harness] $f 가 없습니다. 새 레포라면 /harness:harness-init 으로 셋업할 수 있습니다."
fi
exit 0
