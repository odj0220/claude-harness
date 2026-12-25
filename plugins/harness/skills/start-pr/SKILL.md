---
name: start-pr
description: 작업을 시작할 때 브랜치를 만들고 빈 시작 커밋을 push한 뒤 계획 체크리스트가 담긴 draft PR을 먼저 연다. "작업 시작", "PR 먼저 만들어", "start pr" 같은 요청이나, 계획이 확정되어 구현을 시작하기 직전에 사용.
argument-hint: <작업 설명>
---

# start-pr

구현 전에 PR을 먼저 연다. 이후 push마다 GitHub Actions의 Claude 리뷰가 돈다.

## 순서

1. 확인
   - 작업 트리에 커밋하지 않은 변경이 있으면 사용자에게 어떻게 할지 묻는다 (이번 작업에 포함 / stash / 중단).
   - 기본 브랜치 이름을 확인한다: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`
   - 기본 브랜치가 원격에 없으면(빈 레포) 먼저 기본 브랜치를 push해야 PR을 열 수 있다고 알리고, 확인받은 뒤 push한다.
   - 이 세션에서 앞서 작업한 PR이 머지됐는데 그 브랜치가 남아 있으면 `/harness:step-done`의 "머지 뒤 브랜치 정리"대로 먼저 지운다. 다른 세션의 브랜치는 건드리지 않는다.
2. 계획
   - 이미 대화에서 확정된 계획이 있으면 그것을 쓴다. 없으면 단계별 계획을 제안하고 확인받는다.
3. 브랜치
   - 기본 브랜치를 최신으로 받는다: `git fetch origin && git switch <기본> && git pull --ff-only`
   - 브랜치 이름은 `<종류>/<짧은-영문-슬러그>` 형식. 종류: feat, fix, chore, docs, refactor.
   - `git switch -c <브랜치>`
4. 시작 커밋과 push
   - `git commit --allow-empty -m "작업 시작: <작업 설명>"`
   - `git push -u origin <브랜치>`
5. draft PR
   - 제목: 작업을 한 줄로 (한국어).
   - 본문: `.github/pull_request_template.md`가 있으면 그 형식을 따르고, "계획"에 단계별 체크리스트(`- [ ]`)를 채운다.
   - `gh pr create --draft --base <기본> --title "<제목>" --body-file <임시파일>`
6. `docs/진행상황.md`의 "진행 중"에 이 작업과 PR 링크를 적는다 (첫 단계 커밋에 함께 포함).
7. PR 링크를 사용자에게 알려주고 첫 단계를 시작한다.
