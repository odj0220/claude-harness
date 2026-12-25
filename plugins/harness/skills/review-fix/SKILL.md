---
name: review-fix
description: 현재 브랜치 PR에 달린 Claude(또는 사람) 리뷰 코멘트를 읽고, 반영할 것과 반영하지 않을 것을 이유와 함께 정리해 확인받은 뒤 반영하고, 각 코멘트에 답글을 단다. "리뷰 반영", "리뷰 확인해줘", "review fix", "코멘트 처리" 요청에 사용.
argument-hint: [PR 번호]
---

# review-fix

## 순서

1. PR 찾기: 인자로 받은 번호, 없으면 현재 브랜치의 PR (`gh pr view --json number,url,headRefName`).
2. 코멘트 모으기
   - 요약 코멘트: `gh pr view <번호> --json comments`
   - 인라인 코멘트: `gh api repos/{owner}/{repo}/pulls/<번호>/comments` (path, line, body, id, in_reply_to_id)
   - 리뷰 본문: `gh api repos/{owner}/{repo}/pulls/<번호>/reviews`
   - 이미 답글을 단 코멘트(내 답글이 in_reply_to로 달린 것)는 제외한다.
   - 리뷰가 아직 도는 중이면 최신 커밋의 리뷰가 끝날 때까지 **백그라운드로** 기다린다(짧은 sleep을 반복하지 않는다). Claude Code에서는 Bash `run_in_background: true`로:
     ```bash
     sha=$(git rev-parse HEAD); until r=$(gh run list --branch <브랜치> --workflow claude-review.yml --json headSha,status,conclusion -q "[.[] | select(.headSha==\"$sha\")][0] | \"\(.status) \(.conclusion)\""); [ "${r%% *}" = "completed" ]; do sleep 15; done; echo "$r"
     ```
   - 새 push는 진행 중인 리뷰를 취소한다(동시 실행 취소). 리뷰가 도는 중에 반영할 것이 생기면 모아 두었다가 리뷰가 끝난 뒤 한 번에 push한다.
3. 분류해서 사용자에게 표로 보여준다

   | 코멘트 | 위치 | 판단 | 이유 |
   | --- | --- | --- | --- |
   | 요지 한 줄 | 파일:줄 | 반영 / 반영 안 함 / 나중에 | 한 줄 |

   - 판단 기준: 실제 버그·보안·CLAUDE.md 규칙 위반은 반영. 취향·추측은 근거가 없으면 반영 안 함. 범위 밖의 큰 변경은 "나중에"로 두고 `docs/진행상황.md` 다음 할 일에 적는다.
   - 리뷰가 틀렸다고 판단하면 코드나 문서를 근거로 설명한다.
4. 반영한다. 프로젝트 `CLAUDE.md`가 자율 진행(사용자 확인 없이 반영)을 허용하면 표를 보여주기만 하고 바로 반영하고, 아니면 확인받은 뒤 반영한다. 반영 후 프로젝트 검사(lint, 타입체크, 테스트, 빌드)를 돌린다.
5. `/harness:step-done`으로 커밋·push한다. 커밋 메시지: `리뷰 반영: <요약>`
6. 답글
   - 인라인 코멘트: `gh api repos/{owner}/{repo}/pulls/<번호>/comments/<id>/replies -f body="..."`
   - 요약 코멘트: `gh pr comment <번호> --body "..."` 로 한 번에 정리 (반영한 것 + 커밋, 반영 안 한 것 + 이유, 나중에 할 것)
   - 답글은 한국어로 짧게.
7. PR 본문의 "리뷰 라운드 기록" 표를 갱신한다 (라운드, 커밋, 꼭 고칠 것, 반영). 표가 없으면 만든다. 몇 번 주고받았는지와 무엇이 걸렸는지가 남아서 다음 작업의 설계·검사를 개선하는 근거가 된다.
8. 머지: 프로젝트 `CLAUDE.md`가 Claude의 머지를 허용하고 기준(CI 통과, 최신 커밋 리뷰에 "꼭 고칠 것" 없음, 코멘트 답글 정리)을 모두 채우면 squash 머지하고 `/harness:step-done`의 "머지 뒤 브랜치 정리"대로 이 세션에서 작업한 브랜치면 로컬과 리모트에서 지운다. 허용하지 않거나 기준을 못 채우면 머지하지 않고 사용자에게 알린다.
