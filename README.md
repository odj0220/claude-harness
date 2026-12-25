# claude-harness

Claude Code에서 쓰는 개인 작업 하네스 플러그인.

- **PR 먼저 열기**: 구현 전에 브랜치와 draft PR(계획 체크리스트)을 만든다
- **Claude 자동 리뷰**: PR이 열리거나 push될 때 GitHub Actions에서 Claude Code가 한국어로 리뷰한다 (구독 토큰 사용)
- **@claude 호출**: PR·이슈 코멘트에 `@claude`를 적으면 Claude가 답하거나 수정한다
- **진행상황 기록**: 단계마다 `docs/진행상황.md`를 갱신하고, 새 세션을 열면 자동으로 읽어온다
- **CI**: Node 프로젝트면 lint·타입체크·테스트·빌드 워크플로를 넣는다 (문서만 바뀌면 건너뜀)
- **Actions 사용량 아끼기**: 로컬에서 먼저 검사하고 push는 모아서, 무료 한도와 예산 안내
- **브랜치 정리**: 각 세션은 자기가 작업한 브랜치만, PR이 머지되면 로컬과 리모트에서 지운다 (다른 세션의 브랜치는 머지됐어도 남김)
- **main 보호**: 기본 브랜치에 직접 커밋·push하지 않게 막는다
- **비밀값 커밋 차단**: `.env`, 키 파일, API 키 패턴이 커밋에 들어가면 막는다

## 설치

Claude Code에서:

```
/plugin marketplace add odj0220/claude-harness
/plugin install harness@claude-harness
```

프로젝트 레포의 `.claude/settings.json`에 아래를 넣으면 그 레포를 여는 사람에게 설치를 권한다.

```json
{
  "extraKnownMarketplaces": {
    "claude-harness": { "source": { "source": "github", "repo": "odj0220/claude-harness" } }
  },
  "enabledPlugins": { "harness@claude-harness": true }
}
```

## 구성

| 종류 | 이름 | 하는 일 |
| --- | --- | --- |
| 스킬 | `/harness:harness-init` | CLAUDE.md 틀, 진행상황, .gitignore, PR 템플릿, 리뷰·CI 워크플로 설치 + 시크릿 등록 안내 |
| 스킬 | `/harness:start-pr <작업>` | 브랜치 → 빈 시작 커밋 → draft PR |
| 스킬 | `/harness:step-done` | 검사 → 진행상황 갱신 → 커밋 → push → PR 체크리스트 갱신 → 리뷰 확인, 머지된 뒤 이 세션의 브랜치 정리 |
| 스킬 | `/harness:review-fix` | PR 리뷰 코멘트 정리 → 확인 → 반영 → 답글 |
| 훅 | SessionStart | 현재 브랜치와 `docs/진행상황.md`를 컨텍스트에 넣음 |
| 훅 | PreToolUse(Bash) | `git commit` 전에 비밀값 검사, 발견하면 차단 |
| 훅 | PreToolUse(Bash) | 하네스 레포에서 기본 브랜치 직접 커밋·push 차단. `cd`, `git -C`, `git switch`를 따라가 실제로 커밋하는 레포의 브랜치를 본다. 고치면 `bash tests/guard-main.sh`로 확인 (`HARNESS_ALLOW_MAIN=1`로 우회) |

## 새 레포에 적용하기

1. `/harness:harness-init`
2. 시크릿 등록 (레포마다 한 번). Claude 대화창의 `!`가 아니라 **별도 터미널**에서:
   ```
   claude setup-token                       # 브라우저 로그인 후 sk-ant-oat01-... 토큰 출력
   gh secret set CLAUDE_CODE_OAUTH_TOKEN    # 토큰 붙여넣기 (또는 GitHub 웹 Settings → Secrets → Actions)
   ```
3. `/harness:start-pr <작업 설명>`으로 작업 시작

## 업데이트

이 레포를 고친 뒤 `plugins/harness/.claude-plugin/plugin.json`의 `version`을 올리고 push한다.
설치한 곳에서는 `/plugin update harness@claude-harness` (또는 자동 업데이트).
