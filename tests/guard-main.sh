#!/usr/bin/env bash
# guard-main.sh 시험. 임시 레포 두 개(main에 있는 것과 기능 브랜치에 있는 것)에서 막는지만 본다. 명령은 실행하지 않는다.
hook=$(cd "$(dirname "$0")/.." && pwd)/plugins/harness/hooks/guard-main.sh
T=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$T"' EXIT
make() { # <이름> <하네스 레포인지>
  git init -q -b main "$T/$1"
  if [ "$2" = 1 ]; then mkdir -p "$T/$1/.github/workflows"; : > "$T/$1/.github/workflows/claude-review.yml"; fi
  git -C "$T/$1" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m t
  git -C "$T/$1" update-ref refs/remotes/origin/main HEAD
  git -C "$T/$1" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
}
make main 1; make feat 1; git -C "$T/feat" switch -q -c feat/x; make other 0; mkdir "$T/a b"; make "a b/r" 1
make empty 1; git -C "$T/empty" symbolic-ref -d refs/remotes/origin/HEAD; git -C "$T/empty" update-ref -d refs/remotes/origin/main
fail=0; count=0
check() { # <막힘 2 | 통과 0> <시작 폴더> <명령>
  local got; jq -n --arg c "$3" --arg d "$T/$2" '{tool_input:{command:$c},cwd:$d}' | bash "$hook" >/dev/null 2>&1; got=$?
  count=$((count + 1)); [ $got -eq "$1" ] || { fail=1; echo "틀림: $1 이어야 하는데 $got | $2 | $3"; }
}
msg=$'git commit -F - <<\'EOF\'\n고침\n\ngit push origin main 을 설명한다\nEOF'

# 지금 폴더
check 2 main 'git commit -m x'
check 2 main 'git add -A && git commit -m "x y"'
check 2 main 'git push'
check 2 main 'git push -u origin HEAD 2>&1 | tail -3'
check 2 main 'git -c user.name=a commit -m x'
check 2 main 'if true; then git commit -m x; fi'
check 2 main 'GIT_EDITOR=true git commit --amend'
check 0 feat 'git commit -m x && git push -u origin feat/x'
check 0 feat 'git push && gh pr create --base main'
check 2 feat 'git push origin main'
check 2 feat 'git push origin HEAD:main'
check 2 feat 'git push origin +feat/x:refs/heads/main'
check 2 feat 'git push --all origin'
check 2 feat 'git push origin --delete main'
check 0 other 'git commit -m x && git push'
check 0 empty 'git commit -m x && git push -u origin main'
# 다른 레포
check 2 feat "cd $T/main && git commit -m x"
check 2 feat 'cd ../main && git commit -m x'
check 2 feat "git -C $T/main commit -m x"
check 2 feat "git -C '$T/a b/r' push"
check 2 feat "R=$T/main; cd \"\$R\" && git commit -m x"
check 2 other "cd $T/main; git push"
check 0 main "cd $T/feat && git commit -m x && git push"
check 0 main "git -C ../feat commit -m x"
check 0 main "cd $T/other && git commit -m x"
check 0 feat "(cd $T/main && git status) && git commit -m x"
check 2 main "(cd $T/feat && git status) && git commit -m x"
check 2 main 'cd "$NO_SUCH_VAR_HERE" && git commit -m x'
check 0 main "cd $T/new-folder && git commit -m x"
# 같은 명령줄에서 브랜치 옮기기
check 0 main 'git switch -c feat/new && git commit -m x && git push -u origin feat/new'
check 0 main 'git checkout -b feat/new origin/main && git commit -m x'
check 2 feat 'git switch main && git commit -m x'
check 2 feat 'git checkout -q main; git pull; git push'
check 0 feat 'git checkout main -- a.txt; git commit -m x'
# 기본 브랜치에 있어도 다른 브랜치만 건드리는 push
check 0 main 'git push origin --delete feat/x'
check 0 main 'git push origin :feat/x feat/y'
check 0 main 'git push origin v1.0'
check 2 main 'git push origin --delete feat/x && git push'
# 글자만 있는 것
check 0 main 'echo "git push 하세요"'
check 0 main 'grep -rn "git commit" docs'
check 0 main $'cat > a.md <<EOF\ngit commit -m x\nEOF'
check 0 main '# git push'
check 0 feat "$msg"
check 2 main "$msg"
check 0 feat "git commit -m \"막는다: cd ../main; git push origin main\""
check 2 feat "$msg"$'\ngit push origin main'
# 셸에 넘긴 명령
check 2 main 'bash -c "git commit -m x"'
check 2 main $'bash <<EOF\ngit commit -m x\nEOF'
# 우회
check 0 main 'HARNESS_ALLOW_MAIN=1 git commit -m x'
[ $fail -eq 0 ] && echo "모두 통과 (${count}개)"; exit $fail
