#!/usr/bin/env bash
# git commit 전에 비밀값 파일이나 키 패턴이 커밋에 들어가는지 검사해서 막는다.
input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)
case "$cmd" in
  *"git commit"*|*"git -C"*commit*) ;;
  *) exit 0 ;;
esac

cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# 커밋에 들어갈 파일: 스테이징된 것이 있으면 그것만 본다 (빌드 결과 같은 무관한 새 파일 때문에 막지 않게).
# 스테이징이 비어 있으면 -a / add 를 같은 명령에서 할 수 있으니 수정됨 + 무시되지 않은 새 파일까지 본다.
staged=$(git diff --cached --name-only 2>/dev/null)
all=""
case " $cmd " in *" -a"*|*" --all"*|*" -"[a-zA-Z]*a*" "*|*"git add"*) all=1 ;; esac
if [ -n "$staged" ] && [ -z "$all" ]; then
  files=$staged
  untracked=""
  diffs() { git diff --cached; }
else
  files=$( { git diff --name-only; git ls-files --others --exclude-standard; } 2>/dev/null | sort -u)
  untracked=$(git ls-files --others --exclude-standard 2>/dev/null)
  diffs() { git diff; }
fi

bad_files=$(printf '%s\n' "$files" | grep -E '(^|/)(\.env(\..+)?|.*\.pem|.*\.p12|.*\.key|id_rsa|id_ed25519|credentials\.json|service-account.*\.json)$' | grep -vE '\.env\.(example|sample|template)$')

patterns='sk-ant-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|xox[baprs]-[A-Za-z0-9-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|AIza[0-9A-Za-z_-]{35}'
# -a: 바이너리 파일도 글자로 보고 찾는다 ("Binary file matches" 오탐 방지)
hits=$( { diffs; [ -n "$untracked" ] && printf '%s\n' "$untracked" | while IFS= read -r u; do [ -f "$u" ] && cat "$u"; done; } 2>/dev/null | grep -aE '^\+|^[^-]' | grep -aoE "$patterns" | head -3)

if [ -n "$bad_files" ] || [ -n "$hits" ]; then
  {
    echo "[harness] 커밋을 막았습니다: 비밀값이 들어갈 수 있습니다."
    [ -n "$bad_files" ] && echo "- 비밀값 파일: $(printf '%s' "$bad_files" | tr '\n' ' ')"
    [ -n "$hits" ] && echo "- 키처럼 보이는 값: $(printf '%s' "$hits" | cut -c1-12 | sed 's/$/…/' | tr '\n' ' ')"
    echo "비밀값은 환경 변수로 옮기고 해당 파일을 .gitignore에 넣은 뒤 다시 커밋하세요. 의도한 것이라면 사용자에게 확인받으세요."
  } >&2
  exit 2
fi
exit 0
