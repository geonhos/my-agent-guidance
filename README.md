# my-agent-guidance

Claude Code plugin marketplace입니다. 작업별 guidance를 묶음마다 plugin 하나로 둡니다.

한국어 문서 작성처럼 작업에 따라 달라지는 규칙을 이 저장소에서 관리합니다.

## 설치

```text
/plugin marketplace add geonhos/my-agent-guidance
/plugin install ko@my-agent-guidance
/plugin install en@my-agent-guidance
/plugin install git@my-agent-guidance
/plugin install docs@my-agent-guidance
/plugin install coding@my-agent-guidance
/plugin install testing@my-agent-guidance
```

manifest에 `version`이 없어서 설치한 plugin은 이 저장소의 commit을 따라갑니다.

## 사용

hook이 있는 plugin은 세션을 시작할 때 규칙의 짧은 형태를 세션 context에 넣습니다. 전체 규칙은 skill에 있습니다. 작업이 skill의 `description`에 맞으면 agent가 그 skill을 로드합니다.

## Plugin 목록

| plugin | skill | 다루는 내용 | SessionStart hook |
|--------|-------|-------------|-------------------|
| `ko` | `korean-writing` | 한국어 글쓰기 규칙 | 있음 |
| `en` | `english-writing` | 영어로 글을 쓰는 규칙 | 있음 |
| `git` | `git-workflow` | Git과 GitHub 작업 규칙 | 있음 |
| `docs` | `document-structure` | 문서의 구조를 정하는 규칙 | 없음 |
| `coding` | `code-changes` | 코드를 고칠 때 지키는 행동 규칙 | 있음 |
| `testing` | `test-writing` | 테스트를 쓰고 실행하는 규칙 | 있음 |

`coding`의 출처는 Jiayuan Zhang이 Karpathy의 글에서 정리한 `CLAUDE.md`(https://github.com/multica-ai/andrej-karpathy-skills)입니다. `coding`의 규칙은 그 일부를 골라 고쳐 쓴 것입니다. MIT License 고지문은 `plugins/coding/NOTICE`에 있습니다.

web, backend 묶음은 아직 없습니다.

## Verification

plugin을 로드해 본 결과는 [docs/probes.md](docs/probes.md)에 있습니다.
