# my-agent-guidance

Claude Code plugin marketplace입니다. 작업별 guidance를 묶음마다 plugin 하나로 둡니다. 한국어 문서를 쓸 때처럼 작업에 따라 달라지는 규칙을 이 저장소에서 관리합니다. Claude Code로 작업하는 사람이 이 저장소를 사용합니다. 이 저장소의 plugin에는 guidance만 있고, tool 호출을 거부하는 hook은 없습니다.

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

manifest에는 `version`이 없습니다. 그래서 설치한 plugin의 버전은 commit SHA의 앞 12자입니다.

## 사용

hook이 있는 plugin에서는 hook이 규칙의 짧은 형태를 세션 context에 넣습니다. 전체 규칙은 skill에 있습니다. hook의 출력은 모든 세션의 context에 들어가므로 짧게 유지합니다. `docs`에는 모든 세션에 필요한 내용이 없어서 hook이 없습니다.

## Plugin 목록

| plugin | skill | 다루는 내용 | SessionStart hook |
|--------|-------|-------------|-------------------|
| `ko` | `korean-writing` | 한국어로 글을 쓰는 규칙 | 있음 |
| `en` | `english-writing` | 영어로 글을 쓰는 규칙 | 있음 |
| `git` | `git-workflow` | Git과 GitHub 작업 규칙 | 있음 |
| `docs` | `document-structure` | 문서의 구조를 정하는 규칙 | 없음 |
| `coding` | `code-changes` | 코드를 고칠 때 지키는 행동 규칙 | 있음 |
| `testing` | `test-writing` | 테스트를 쓰고 실행하는 규칙 | 있음 |

`coding`의 출처는 Jiayuan Zhang이 Karpathy의 글에서 정리한 `CLAUDE.md`(https://github.com/multica-ai/andrej-karpathy-skills)입니다. `coding`의 규칙은 그 일부를 골라 고쳐 쓴 것입니다. MIT License 고지문은 `plugins/coding/NOTICE`에 있습니다.

web, backend 묶음은 아직 없습니다.

## Verification

plugin을 로드해 본 결과는 [docs/probes.md](docs/probes.md)에 있습니다. GitHub에서 설치하는 방법은 시험하지 않았습니다.
