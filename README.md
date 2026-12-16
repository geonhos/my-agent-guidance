# my-agent-guidance

Claude Code plugin marketplace입니다. 작업별 guidance를 묶음마다 plugin 하나로 둡니다. 한국어 문서를 쓸 때처럼 작업에 따라 달라지는 규칙을 이 저장소에서 관리합니다. Claude Code로 작업하는 사람이 이 저장소를 사용합니다. 이 저장소에는 guidance만 있고, tool 호출을 거부하는 hook은 없습니다.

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
| `testing` | `test-writing`, `debugging` | 테스트를 쓰고 실행하는 규칙, 실패의 원인을 찾는 규칙 | 있음 |

`coding`의 출처는 둘입니다. 규칙 1-12의 출처는 Jiayuan Zhang이 Karpathy의 글에서 정리한 `CLAUDE.md`(https://github.com/multica-ai/andrej-karpathy-skills)입니다. 규칙 1-12는 그 일부를 골라 고쳐 쓴 것입니다. 규칙 13-14는 obra/superpowers 5.1.0의 `verification-before-completion`(MIT)에서 고쳐 쓴 것입니다. MIT License 고지문은 `plugins/coding/NOTICE`에 있습니다.

`testing`의 `debugging` 스킬은 `systematic-debugging`(MIT)을 고쳐 쓴 것입니다. 출처는 obra/superpowers 5.1.0입니다. 고지문은 `plugins/testing/NOTICE`에 있습니다.

web, backend 묶음은 아직 없습니다.

## 스킬을 쓰는 규칙

스킬은 `plugins/<plugin>/skills/<name>/SKILL.md`에 둡니다. frontmatter의 `name`은 폴더 이름과 같아야 합니다.

- `SKILL.md`의 1행은 `---`이고, 뒤의 `---` 행이 frontmatter를 닫습니다.
- frontmatter에 `name:` 행과 `description:` 행은 각각 하나만 둡니다.
- `description`에는 스킬이 다루는 내용과 스킬을 불러올 때를 씁니다. 길이는 1자 이상 1024자 이하이고, 감싼 따옴표는 세지 않습니다.
- `description`의 값에 콜론과 공백(`: `)이 있으면 값 전체를 같은 따옴표(`"` 또는 `'`)로 감쌉니다.
- 본문에 전체 규칙을 씁니다. plugin의 SessionStart hook에는 짧은 형태만 두고 스킬 이름을 적습니다.
- 규칙은 bullet 하나에 하나씩 쓰고, 조건은 그 규칙 안에 씁니다.
- 출처와 라이선스를 밝힙니다. 글을 고쳐 쓴 경우에는 plugin 폴더에 `NOTICE`를 둡니다.
- hook의 heredoc에는 apostrophe를 쓰지 않습니다. bash 3.2가 파싱에 실패하고 hook이 아무것도 출력하지 않습니다.
- `/bin/bash tests/test-hooks.sh`가 hook의 스킬 참조를 검사합니다. 이 테스트는 `SKILL.md`에서 frontmatter 규칙만 검사합니다.

## Verification

plugin을 로드해 본 결과는 [docs/probes.md](docs/probes.md)에 있습니다. GitHub에서 설치하는 방법은 시험하지 않았습니다.

[tests/test-hooks.sh](tests/test-hooks.sh)는 hook, `hooks.json`, marketplace의 source 폴더, 모든 `SKILL.md`를 검사합니다. 이 테스트는 `SKILL.md`에서 frontmatter 규칙만 검사합니다. 실행 명령은 `/bin/bash tests/test-hooks.sh`입니다.
CI는 pull request와 `main` push 때 `macos-15`에서 이 테스트를 실행합니다. 설정은 [.github/workflows/test.yml](.github/workflows/test.yml)에 있습니다.
