# plugin을 로드해 본 결과

2026-12-07, Claude Code 2.1.337. 모든 실행은 headless 세션(`claude -p --model haiku`)입니다. 작업 폴더는 빈 폴더(`/tmp/ko-probe-cwd`)입니다. 실행은 4회입니다(상한 8회).

## 결과

| 확인 | 결과 |
|------|------|
| (a) headless 세션에서 skill이 로드됩니다 | 로드됩니다. 해석된 이름은 `ko:korean-writing`입니다. |
| (b) SessionStart hook 출력이 세션 context에 들어갑니다 | 들어갑니다. 세션이 "Korean text for the user (replies, ..."로 시작하는 블록을 인용했습니다. |
| (c) plugin이 없어도 같은 prompt가 exit 0으로 끝납니다 | exit 0입니다. skill은 `korean-writing` 하나만 보이고 hook 블록은 없습니다. |
| marketplace 경로로 켜도 같은 결과입니다 | 같습니다. 단 `--settings`가 `~/.claude/plugins`에 상태를 남겼습니다(아래). |

## 실행

1. `--plugin-dir plugins/ko`. 이름에 `korean`이 든 skill을 물었더니 두 개가 나왔습니다. `korean-writing`과 `ko:korean-writing`입니다. 앞의 것은 기존 `~/.claude/skills/korean-writing` 링크입니다. hook 블록은 들어왔습니다.
2. `--plugin-dir plugins/ko`로 `ko:korean-writing`을 이름 그대로 호출했습니다. 호출이 성공했습니다. 본문에 `## Review criteria for Style`과 "SessionStart hook carries"가 있습니다. 기존 링크의 skill에는 두 문구가 없으므로 본문은 새 plugin의 것입니다.
3. plugin 없음. 1번과 같은 prompt입니다. exit 0, skill은 `korean-writing`뿐이고 hook 블록은 `NONE`입니다.
4. `--settings`에 `extraKnownMarketplaces`(directory 형식)와 `enabledPlugins`를 줬습니다. 키는 `ko@my-agent-guidance`입니다. `ko:korean-writing`이 로드되고 hook 블록도 들어왔습니다.

## 알아 둘 점

- **이름**: plugin skill의 이름은 `ko:korean-writing`입니다. 기존 `korean-writing` 링크가 남아 있으면 두 이름이 같이 보입니다. 그 링크를 지우면 하나만 남습니다.
- **hook 본문의 이름**: hook 본문이 `ko:korean-writing`을 가리킵니다. 이 이름을 바꾸면 hook도 고쳐야 합니다.
- **`--settings`의 부작용**: 4번 실행이 `~/.claude/plugins/`에 흔적을 남겼습니다. `known_marketplaces.json`과 `installed_plugins.json`에 항목을 쓰고, `data/` 아래에 빈 폴더 둘을 만들었습니다. 작성자가 이 시험이 만든 항목만 지웠습니다. 다른 항목은 그대로입니다. 같은 시험을 다시 하면 같은 흔적이 남습니다.
- **버전**: 그 흔적의 `version`은 commit SHA의 앞 12자(`6ed8817bd85a`)였습니다. manifest에 `version`이 없기 때문이며, 의도한 동작입니다.
- **시험하지 않은 것**: GitHub 원격 marketplace 설치입니다.
  - 설치 명령은 `/plugin marketplace add geonhos/my-agent-guidance`입니다.
  - plugin이 `main`에 merge된 뒤에 시험할 수 있습니다. 시험하면 `~/.claude`가 바뀝니다.

# plugin `docs`를 로드해 본 결과

2026-12-07, Claude Code 2.1.337. 모든 실행은 headless 세션(`claude -p --model haiku`)입니다. 작업 폴더는 빈 폴더(`/tmp/docs-probe-cwd`)입니다. 실행은 3회입니다(상한 4회). `--plugin-dir`만 썼고 `--settings`는 쓰지 않았습니다. 그래서 `~/.claude/plugins`에 흔적이 남지 않았다고 추정합니다. 그 폴더는 확인하지 않았습니다.

## 결과

| 확인 | 결과 |
|------|------|
| (a) headless 세션에서 skill이 로드됩니다 | 로드됩니다. 해석된 이름은 `docs:document-structure`입니다. |
| 로드한 본문이 plugin의 SKILL.md입니다 | 맞습니다. 본문은 제목 `# Document structure guide`로 시작합니다. 모델이 제목 다음의 첫 문장 `Use this before you create or restructure a document.`를 인용했고, 본문은 `## Review criteria` 절로 끝납니다. |
| (b) SessionStart hook | 해당 없습니다. `docs`에는 `hooks/` 폴더가 없습니다. |
| (c) plugin이 없어도 같은 prompt가 exit 0으로 끝납니다 | exit 0입니다. 이름에 `document`가 든 skill이 없어 `NONE`이 나왔습니다. |

## 실행

1. `--plugin-dir plugins/docs`. 이름에 `document`가 든 skill을 물었더니 `docs:document-structure` 하나가 나왔습니다. exit 0입니다.
2. `--plugin-dir plugins/docs`로 `docs:document-structure`를 이름 그대로 호출했습니다. 호출이 성공했습니다(exit 0). 모델이 인용한 첫 문장과 `#`·`##` 제목이 SKILL.md와 같습니다.
3. plugin 없음. 1번과 같은 prompt입니다. exit 0, 출력은 `NONE`입니다.

## 한계

- 모델이 본문을 인용한 결과로 확인했습니다. 파일을 바이트 단위로 비교하지는 않았습니다.
- marketplace 경로로 켜는 시험과 GitHub 원격 설치는 하지 않았습니다. 이 두 가지는 `ko` 절의 내용이 그대로 적용된다고 가정하지 않고 시험하지 않은 것으로 둡니다.
