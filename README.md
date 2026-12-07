# my-agent-guidance

Claude Code plugin marketplace입니다. 작업별 guidance를 묶음마다 plugin 하나로 둡니다.

한국어 문서 작성처럼 작업에 따라 달라지는 규칙을 이 저장소에서 관리합니다. 다른 저장소는 plugin을 켜서 그 규칙을 씁니다. 이 저장소는 그 저장소들을 알지 못합니다.

## Plugin 목록

| plugin | 내용 |
|--------|------|
| `ko` | 한국어 글쓰기 규칙: `korean-writing` skill과 SessionStart hook |

`ko`의 구성은 다음과 같습니다.

- `korean-writing` skill: 이슈, PR 본문, 한국어 문서를 쓸 때 불러오는 전체 규칙입니다. 끝에 한국어 글을 검토할 때 쓰는 Style 기준이 있습니다.
- SessionStart hook: 규칙의 짧은 형태를 `additionalContext`로 넣습니다. startup, resume, clear, compact에서 실행하며 약 400 token입니다.

web, backend, docs, commit 형식 묶음은 아직 없습니다.

## 켜는 방법

marketplace를 등록하고 plugin을 설치한 뒤 `enabledPlugins`에 켭니다.

```text
/plugin marketplace add geonhos/my-agent-guidance
/plugin install ko@my-agent-guidance
```

`enabledPlugins`는 다음 두 곳 중 한 곳에 씁니다.

- 사용자 범위: `~/.claude/settings.json`. 모든 저장소에 적용됩니다.
- 저장소 범위: 대상 저장소에 커밋하는 `.claude/settings.json`. 그 저장소에만 적용됩니다.

```json
{
  "enabledPlugins": {
    "ko@my-agent-guidance": true
  }
}
```

`.claude/settings.local.json`에는 쓰지 마십시오. git worktree와 headless 세션(`claude -p`)은 사용자 범위 설정과 커밋된 설정을 읽습니다. 개인용 `settings.local.json`은 적용되지 않을 수 있습니다.

Claude Code 문서에 따르면 저장소 범위로만 켜도 plugin이 기기에 설치되어 있어야 합니다. 그래서 기기마다 `/plugin install`을 한 번 실행해야 합니다. 다만 원격 설치를 시험하지 않아서 이 동작은 확인하지 못했습니다. 자세한 내용은 [docs/probes.md](docs/probes.md)에 있습니다.

## 바뀌지 않는 이름

다른 저장소가 아래 이름을 참조하므로 바꾸지 마십시오. `ko@my-agent-guidance` 키는 각 저장소나 사용자의 `settings.json`에 있습니다. 이름을 바꾸면 그 키를 쓰는 `settings.json`을 모두 고쳐야 합니다.

| 대상 | 이름 |
|------|------|
| marketplace | `my-agent-guidance` |
| plugin | `ko` |
| skill | `ko:korean-writing` |
| `enabledPlugins` 키 | `ko@my-agent-guidance` |

- skill `description`은 이슈, PR 본문, 한국어 문서, README를 쓸 때 불러오게 유지합니다.
- SessionStart hook 출력은 짧게 유지합니다. 모든 세션의 context에 들어가기 때문입니다.
- plugin manifest에는 `version`을 쓰지 않습니다. 버전은 commit SHA로 정해지고, commit마다 갱신됩니다.

## 검사

```sh
sh tests/check.sh
```

다음을 확인합니다.

- JSON 파일의 문법과 이름 규칙
- hook 스크립트의 `bash -n`과 shellcheck(error 수준)
- hook 출력의 JSON 형식
- 추적 파일에 이 저장소를 쓰는 도구의 이름이 없는지 (이 저장소는 그 도구를 알지 못합니다)

## Verification

plugin을 로드해 본 결과는 [docs/probes.md](docs/probes.md)에 있습니다.
