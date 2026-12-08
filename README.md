# my-agent-guidance

Claude Code plugin marketplace입니다. 작업별 guidance를 묶음마다 plugin 하나로 둡니다.

한국어 문서 작성처럼 작업에 따라 달라지는 규칙을 이 저장소에서 관리합니다. 다른 저장소는 plugin을 켜서 그 규칙을 씁니다. 이 저장소는 그 저장소들을 알지 못합니다.

## Plugin 목록

| plugin | 내용 |
|--------|------|
| `ko` | 한국어 글쓰기 규칙: `korean-writing` skill과 SessionStart hook |
| `en` | 영어로 글을 쓰는 규칙: `english-writing` skill과 SessionStart hook |
| `git` | Git과 GitHub 작업 규칙: `git-workflow` skill과 SessionStart hook |
| `docs` | 문서의 구조를 정하는 규칙: `document-structure` skill. hook은 없습니다 |
| `coding` | 코드를 고칠 때 지키는 행동 규칙: `code-changes` skill과 SessionStart hook |
| `testing` | 테스트를 쓰고 실행하는 규칙: `test-writing` skill과 SessionStart hook |

`ko`의 구성은 다음과 같습니다.

- `korean-writing` skill: 이슈, PR 본문, 한국어 문서를 쓸 때 불러오는 전체 규칙입니다. 끝에 한국어 글을 검토할 때 쓰는 Style 기준이 있습니다.
- SessionStart hook: 규칙의 짧은 형태를 `additionalContext`로 넣습니다. startup, resume, clear, compact에서 실행하며 약 400 token입니다.

`en`의 구성은 다음과 같습니다.

- `english-writing` skill은 전체 규칙입니다. 다음 글을 쓸 때 불러옵니다. agent prompt, task brief, report, wiki page, 영어 문서입니다. 끝에 영어 글을 검토할 때 쓰는 Style 기준이 있습니다.
- SessionStart hook: 규칙의 짧은 형태를 `additionalContext`로 넣습니다. startup, resume, clear, compact에서 실행하며 약 190 token입니다.

`git`의 구성은 다음과 같습니다.

- `git-workflow` skill은 전체 규칙입니다. 이슈, branch 이름, commit 메시지, PR, label을 다룰 때 불러옵니다. 끝에 변경을 검토할 때 쓰는 기준이 있습니다.
- SessionStart hook: 규칙의 짧은 형태를 `additionalContext`로 넣습니다. startup, resume, clear, compact에서 실행하며 약 160 token입니다.

`docs`의 구성은 다음과 같습니다.

- `document-structure` skill: 문서를 만들거나 구조를 고치기 전에 불러옵니다. 대상은 README, 결정 기록, 조사 노트, probe 노트입니다. 문제를 해결하는 페이지, how-to, 계획도 대상입니다. 문서 종류마다 쓰는 절과 모든 문서에 적용하는 규칙, 구조를 검토하는 기준이 들어 있습니다. 문장 스타일은 다루지 않습니다.
- hook은 없습니다. skill `description`이 문서를 쓸 때 skill을 불러오게 합니다. 모든 세션의 context에 넣을 내용은 없습니다.

`coding`의 구성은 다음과 같습니다.

- `code-changes` skill: 코드를 쓰거나 고치거나 검토할 때 불러오는 전체 규칙입니다. 끝에 diff에서 확인하는 검토 기준이 있습니다.
- SessionStart hook: 규칙의 짧은 형태를 `additionalContext`로 넣습니다. startup, resume, clear, compact에서 실행하며 약 200 token입니다.
- 출처: 이 plugin의 규칙은 Jiayuan Zhang이 Karpathy의 글에서 정리한 `CLAUDE.md`(https://github.com/multica-ai/andrej-karpathy-skills)에서 일부를 골라 고쳐 쓴 것입니다. MIT License 고지문은 `plugins/coding/NOTICE`에 있습니다.

`testing`의 구성은 다음과 같습니다.

- `test-writing` skill은 전체 규칙입니다. 다음 경우에 불러옵니다. 테스트를 추가하거나 고치거나 검토하기 전입니다. 실행할 테스트를 고르기 전입니다. 테스트가 실패하거나 불안정할 때입니다. 끝에 diff에서 확인하는 검토 기준이 있습니다.
- SessionStart hook: 규칙의 짧은 형태를 `additionalContext`로 넣습니다. startup, resume, clear, compact에서 실행하며 약 210 token입니다.
- 출처는 세 가지입니다. 첫째는 Kent Beck의 "Test Desiderata"입니다. 둘째는 "Software Engineering at Google"입니다. 셋째는 Martin Fowler의 글 두 편입니다. 문장은 이 plugin에서 새로 썼습니다. 링크는 `test-writing` skill의 `## Sources`에 있습니다.

web, backend 묶음은 아직 없습니다.

## 켜는 방법

marketplace를 등록하고 plugin을 설치한 뒤 `enabledPlugins`에 켭니다.

```text
/plugin marketplace add geonhos/my-agent-guidance
/plugin install ko@my-agent-guidance
/plugin install en@my-agent-guidance
/plugin install git@my-agent-guidance
/plugin install docs@my-agent-guidance
/plugin install coding@my-agent-guidance
/plugin install testing@my-agent-guidance
```

`enabledPlugins`는 다음 두 곳 중 한 곳에 씁니다.

- 사용자 범위: `~/.claude/settings.json`. 모든 저장소에 적용됩니다.
- 저장소 범위: 대상 저장소에 커밋하는 `.claude/settings.json`. 그 저장소에만 적용됩니다.

```json
{
  "enabledPlugins": {
    "ko@my-agent-guidance": true,
    "en@my-agent-guidance": true,
    "git@my-agent-guidance": true,
    "docs@my-agent-guidance": true,
    "coding@my-agent-guidance": true,
    "testing@my-agent-guidance": true
  }
}
```

`settings.local.json`은 git이 추적하지 않아 새 worktree나 다른 clone에는 없습니다.

Claude Code 문서에 따르면 저장소 범위로만 켜도 plugin이 기기에 설치되어 있어야 합니다. 그래서 기기마다 `/plugin install`을 한 번 실행해야 합니다. 다만 원격 설치를 시험하지 않아서 이 동작은 확인하지 못했습니다. 자세한 내용은 [docs/probes.md](docs/probes.md)에 있습니다.

## 바뀌지 않는 이름

다른 저장소가 아래 이름을 참조합니다. 이름을 바꾸지 마십시오.

| 대상 | 이름 |
|------|------|
| marketplace | `my-agent-guidance` |
| plugin | `ko` |
| plugin | `en` |
| plugin | `git` |
| plugin | `docs` |
| plugin | `coding` |
| plugin | `testing` |
| skill | `ko:korean-writing` |
| skill | `en:english-writing` |
| skill | `git:git-workflow` |
| skill | `docs:document-structure` |
| skill | `coding:code-changes` |
| skill | `testing:test-writing` |

- `enabledPlugins` 키는 `ko@my-agent-guidance`, `en@my-agent-guidance`, `git@my-agent-guidance`, `docs@my-agent-guidance`, `coding@my-agent-guidance`, `testing@my-agent-guidance`입니다. 이름을 바꾸면 이 키를 쓰는 `settings.json`을 모두 고쳐야 합니다.
- plugin manifest에 `version`을 추가하지 마십시오. `version`이 없으면 plugin은 commit을 따라갑니다.
- `ko:korean-writing`의 `description`은 다음 글을 쓸 때 불러오게 유지합니다. 이슈, PR 본문, 한국어 문서, README입니다.
- `en:english-writing`의 `description`은 다음 글을 쓸 때 불러오게 유지합니다. agent prompt, task brief, report, wiki page, 영어 문서입니다.
- `git:git-workflow`의 `description`은 다음 경우에 불러오게 유지합니다. 이슈, 브랜치, commit, PR을 만들 때입니다. 이슈에 label을 붙이거나 닫을 때입니다. merge할 때입니다.
- `docs:document-structure`의 `description`은 문서를 만들거나 구조를 고치기 전에 불러오게 유지합니다. 대상은 README, 결정 기록, 조사 노트, probe 노트입니다. 문제를 해결하는 페이지, how-to, 계획도 대상입니다.
- `coding:code-changes`의 `description`은 코드를 쓰거나 고치거나 검토할 때 불러오게 유지합니다.
- `testing:test-writing`의 `description`은 다음 경우에 불러오게 유지합니다. 테스트를 추가하거나 고치거나 검토하기 전입니다. 실행할 테스트를 고르기 전입니다. 테스트가 실패하거나 불안정할 때입니다.
- SessionStart hook 출력은 짧게 유지합니다. 모든 세션의 context에 들어가기 때문입니다.
- 이 규칙을 자동으로 확인하는 검사는 없습니다.

## Verification

plugin을 로드해 본 결과는 [docs/probes.md](docs/probes.md)에 있습니다.
