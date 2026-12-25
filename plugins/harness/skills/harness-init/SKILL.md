---
name: harness-init
description: 현재 레포에 개인 작업 하네스를 셋업한다. CLAUDE.md 틀, docs/진행상황.md, .gitignore, PR 템플릿, Claude PR 자동 리뷰(GitHub Actions)와 @claude 호출 워크플로를 넣고 구독 토큰 시크릿 등록을 안내한다. "하네스 셋업", "harness init", "새 레포 셋업", "PR 리뷰 워크플로 넣어줘" 같은 요청에 사용.
---

# harness-init

현재 레포에 아래 파일을 넣는다. 템플릿은 이 스킬 폴더의 `templates/`에 있다.

| 템플릿 | 넣을 위치 | 이미 있으면 |
| --- | --- | --- |
| `templates/CLAUDE.md` | `CLAUDE.md` | 덮어쓰지 않는다. 템플릿의 "작업 방식" 중 빠진 줄만 제안하고, 확인받은 뒤 추가 |
| `templates/진행상황.md` | `docs/진행상황.md` | 그대로 둔다 |
| `templates/gitignore` | `.gitignore` | 빠진 줄만 추가. 단 `!`로 시작하는 예외 줄은 그 예외를 덮는 규칙(예: `.env.*`)보다 뒤에 와야 하므로 순서를 맞추고, `git check-ignore -v`로 확인 |
| `templates/github/pull_request_template.md` | `.github/pull_request_template.md` | 그대로 둔다 |
| `templates/github/workflows/claude-review.yml` | `.github/workflows/claude-review.yml` | 차이를 보여주고 확인받은 뒤 교체 |
| `templates/github/workflows/claude.yml` | `.github/workflows/claude.yml` | 차이를 보여주고 확인받은 뒤 교체 |
| `templates/github/workflows/ci.yml` | `.github/workflows/ci.yml` | Node 프로젝트일 때만. 패키지 매니저(npm/pnpm/yarn), Node 버전, 실제 있는 스크립트(lint, typecheck, test, build)에 맞춰 고친다. 없는 스크립트 단계는 지운다 |

## 순서

1. 상태 확인
   - git 레포인지, `origin` 원격이 GitHub인지 (`git remote -v`), `gh auth status`가 되는지 확인한다.
   - git 레포가 아니면 사용자에게 원격 주소를 물어 `git init -b main` 후 연결한다.
2. CLAUDE.md가 없으면 프로젝트 이름, 한두 줄 소개, 고유 규칙을 사용자에게 묻거나 레포 내용(README, docs/)에서 채운다. `{{...}}` 자리표시자가 남지 않게 한다.
3. 위 표대로 파일을 넣는다.
4. 커밋한다: `chore: 작업 하네스 셋업 (CLAUDE.md, 진행상황, Claude PR 리뷰)`
   - 기본 브랜치가 원격에 아직 없으면(빈 레포) main에 커밋하고 사용자 확인 후 `git push -u origin main`.
   - 기본 브랜치가 이미 있으면 `/harness:start-pr` 흐름으로 PR을 열어 올린다.
5. 구독 토큰 시크릿 등록 (Claude는 토큰 값을 직접 다루지 않는다)
   - `gh secret list`로 `CLAUDE_CODE_OAUTH_TOKEN`이 이미 있는지 확인한다. 있으면 건너뛴다.
   - 없으면 사용자에게 아래를 안내한다. `claude setup-token`은 대화형이라 Claude 대화창의 `!`로 실행하면 토큰이 보이지 않는다. 반드시 별도 터미널에서 실행하게 한다.
     1. 별도 터미널에서 `claude setup-token` 실행 → 브라우저 로그인 → 출력된 `sk-ant-oat01-...` 토큰 복사 (Claude Pro/Max 구독 필요)
     2. 같은 터미널에서 `gh secret set CLAUDE_CODE_OAUTH_TOKEN` 후 붙여넣기, 또는 GitHub 웹의 Settings → Secrets and variables → Actions → New repository secret
   - gh 토큰에 Secrets 권한이 없으면(403) 웹에서 등록하게 한다.
   - 토큰 값을 대화에 붙여넣지 말라고 알린다.
   - 등록 후 `gh secret list`로 다시 확인한다.
6. Actions 사용량 확인 (비공개 레포만. 공개 레포의 표준 러너는 무료)
   - 요금제마다 매달 무료 사용량이 있고, 작업마다 분 단위로 올림해 쌓인다. 현재 값은 https://docs.github.com/en/billing/concepts/product-billing/github-actions 에서 확인해 알려준다.
   - 다 쓰면 CI·리뷰·배포·예약 작업이 모두 시작되지 않는다. 계속 쓰려면 결제 수단과 Actions 예산이 필요하다고 안내하고, 금액은 사용자가 정하게 한다 (GitHub Settings → Billing → Budgets).
   - PR 미리보기 배포를 붙일 때는 push마다 돌리지 말고 라벨(예: `preview`)이 있는 PR에서만 돌게 한다. 라벨을 떼거나 PR을 닫으면 정리한다.
7. 결과 보고: 넣은 파일, 커밋, 시크릿 상태, 다음 단계(`/harness:start-pr <작업 설명>`)를 알려준다.

## 참고

- CI는 `paths-ignore`로 문서만 바뀐 PR을 건너뛴다. 브랜치 보호에서 이 CI를 필수 검사로 걸면 문서 PR이 계속 대기 상태로 남으니, 그때는 `paths-ignore` 대신 작업 안에서 건너뛴다.
- 리뷰 워크플로는 PR이 열리거나 push될 때 돈다. 같은 PR에서 새 push가 오면 이전 리뷰는 취소된다. 변경 파일이 없는 PR(빈 시작 커밋)은 건너뛴다.
- PR이 머지된 브랜치는 로컬과 리모트에서 모두 지운다. 순서는 `/harness:step-done`의 "머지 뒤 브랜치 정리"에 있고, 세션을 열면 훅이 정리할 후보를 알려 준다.
- `main` 직접 커밋·push는 훅이 막는다 (이 레포에 `claude-review.yml`이 있을 때만). 원격에 기본 브랜치가 아직 없는 첫 push는 허용한다.
- `@claude` 워크플로는 레포 소유자(OWNER)의 코멘트에만 반응한다.
- 워크플로 파일은 기본 브랜치에 있는 것과 PR의 것이 같아야 action이 실행된다. 워크플로를 처음 넣는 PR에서는 리뷰가 실패할 수 있으니, 가능하면 기본 브랜치에 먼저 넣는다.
