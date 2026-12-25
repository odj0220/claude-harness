---
name: step-done
description: 작업 한 단계를 끝냈을 때 진행상황 갱신, 커밋, push, PR 체크리스트 갱신, 리뷰 확인을 한 번에 하고, 머지된 브랜치를 로컬과 리모트에서 정리한다. 단계 구현을 마친 직후, 또는 "단계 완료", "커밋하고 올려", "step done" 요청, PR이 머지된 뒤 "브랜치 정리" 요청에 사용.
argument-hint: [완료한 단계 설명]
---

# step-done

## 순서

1. 확인
   - `git status`, `git diff`로 이번 단계 변경을 확인한다. 이번 단계와 상관없는 변경이 섞여 있으면 사용자에게 묻는다.
   - 프로젝트에 테스트·린트·타입체크·빌드 명령이 있으면 실행한다. 실패하면 커밋하지 않고 고친다. 실행할 수 없었던 것은 보고에 적는다.
2. `docs/진행상황.md` 갱신: 완료한 것, 진행 중인 것, 다음 할 일, 막힌 점. 날짜는 절대 날짜로 적는다.
3. 커밋
   - 관련 파일만 스테이징한다 (`git add -A` 대신 경로 지정).
   - 메시지는 한국어, 첫 줄에 이번 단계 요약. 예: `레시피 목록·상세 화면 추가`
4. push: `git push`
   - push마다 CI·리뷰(있으면 미리보기 배포)가 돌아 Actions 사용량을 쓴다. 로컬 검사를 통과한 뒤에 하고, 자잘한 수정은 모아서 한 번에 한다.
   - 급하지 않은 작은 제안(문구, 드문 경우)만 남았으면 그것만으로 다시 push하지 말고, 다음 변경에 넣겠다고 답글을 단다.
5. PR 갱신
   - 현재 브랜치의 PR을 찾는다: `gh pr view --json number,body,url`
   - 본문의 계획 체크리스트에서 끝난 단계를 `- [x]`로 바꿔 `gh pr edit --body-file`로 갱신한다.
   - 계획의 모든 단계가 끝났으면 사용자에게 확인받고 `gh pr ready`로 draft를 해제한다.
   - PR이 없으면 `/harness:start-pr`을 먼저 하자고 제안한다.
6. 리뷰 확인
   - 이전 push에 대한 리뷰 코멘트 중 답하지 않은 것이 있으면 `/harness:review-fix` 흐름으로 정리해 사용자에게 보여준다.
   - CI 결과도 확인한다: `gh pr checks`. 실패하면 원인을 보고 고친다.
   - 문서만 바뀐 PR은 CI가 없다. Claude 리뷰만 확인한다.
   - 모든 작업이 몇 초 만에 실패하면 코드 문제가 아니라 결제·한도 문제일 수 있다. `gh run view <id>`의 ANNOTATIONS를 보고, 맞으면 사용자에게 알린다 (결제나 예산은 직접 바꾸지 않는다).
   - 방금 push한 커밋의 리뷰는 몇 분 걸린다. 기다리지 말고 다음 단계로 넘어가되, 다음 step-done에서 확인한다.
7. PR은 머지하지 않는다. 머지는 사용자가 한다. 프로젝트 `CLAUDE.md`가 Claude의 머지를 허용하면 그 기준을 따른다.
8. PR이 머지됐으면 아래 "머지 뒤 브랜치 정리"를 한다. 아직이면 머지된 뒤에 한다(다음 `/harness:start-pr`이 다시 확인한다).

## 머지 뒤 브랜치 정리

작업이 끝나고 PR이 머지된 브랜치는 로컬과 리모트에서 모두 지운다. 따로 확인받지 않아도 된다. 지운 것과 남긴 것은 보고한다.

1. 커밋하지 않은 변경이 있으면 멈추고 사용자에게 묻는다. 없으면 최신으로 받는다: `git fetch origin --prune && git switch <기본> && git pull --ff-only`
2. 이번에 작업한 브랜치마다 확인한다: `gh pr list --head <브랜치> --state all --json number,state,headRefOid`
   - 가장 최근 PR이 `MERGED`이고, 로컬과 리모트의 마지막 커밋이 `headRefOid`와 같거나 이미 기본 브랜치에 들어 있을 때만 지운다.
   - **지우지 않는다:** 기본 브랜치, PR이 없거나 열려 있는 브랜치, 머지하지 않고 닫은 PR, 머지 뒤에 새 커밋이 생긴 브랜치, 다른 열린 PR의 base인 브랜치(`gh pr list --base <브랜치>`), 다른 worktree에서 쓰는 브랜치, 다른 사람이나 다른 작업의 브랜치. 애매하면 남기고 알린다.
3. 로컬: `git branch -d <브랜치>`. squash 머지면 `-d`가 거부하므로, 마지막 커밋이 `headRefOid`와 같은지 다시 보고 `git branch -D <브랜치>`로 지운다.
4. 리모트: 남아 있으면(`git ls-remote --heads origin <브랜치>`) `gh api -X DELETE repos/{owner}/{repo}/git/refs/heads/<브랜치>`. 기본 브랜치에서 `git push`를 쓰면 main 보호 훅이 막으므로 이 명령을 쓴다.
5. `git fetch origin --prune` 뒤에 `git branch -a`로 남은 것을 확인한다.
