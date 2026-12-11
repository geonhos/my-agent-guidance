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

## `en` plugin

2026-12-07, Claude Code 2.1.337. 모든 실행은 headless 세션(`claude -p --model haiku`)입니다. 작업 폴더는 빈 폴더(`/tmp/en-probe-cwd`)입니다. 실행은 `--plugin-dir`만 썼고 4회입니다(상한 4회). `--settings` 경로는 쓰지 않았습니다.

| 확인 | 결과 |
|------|------|
| `bash plugins/en/hooks/session-start.sh` 출력이 유효한 JSON입니다 | 유효합니다. `python3 -m json.tool`이 통과했고 `ko`와 같은 `hookSpecificOutput` 구조입니다. 출력은 854 byte입니다. |
| (a) headless 세션에서 skill이 로드됩니다 | 로드됩니다. 해석된 이름은 `en:english-writing`입니다. |
| (b) SessionStart hook 출력이 세션 context에 들어갑니다 | 들어갑니다. 세션이 "English text (code comments, commits, PR titles, prompts, briefs, reports, docs)"로 시작하는 블록을 인용했습니다. |
| (c) plugin이 없으면 `en` skill과 hook 블록이 없습니다 | 3번에서 `english` skill이 보이지 않았고 `en` hook 블록도 없었습니다. 3번의 exit code는 기록하지 못했습니다. 4번은 prompt가 달라 3번의 exit code를 대신하지 않습니다. |

### 실행

1. `--plugin-dir plugins/en`. 이름에 `english`가 든 skill을 물었더니 `en:english-writing` 하나가 나왔습니다. hook 블록도 들어왔습니다.
2. `--plugin-dir plugins/en`으로 `en:english-writing`을 호출했습니다. 호출이 성공했습니다. 본문에 `## Review criteria for Style`과 "SessionStart hook carries"가 있습니다.
3. plugin 없음. 1번과 같은 prompt입니다. skill은 `NONE`이고 `en` hook 블록도 `NONE`입니다.
4. plugin 없음. "Reply with the single word OK."를 보냈습니다. 3번의 exit code를 기록하지 못해 한 실행입니다. prompt가 달라 3번의 exit code를 대신하지 않습니다. 이 실행은 exit 0이고 `OK`를 돌려줬습니다.

### 알아 둘 점

- 3번의 응답이 `ko` hook 블록("Korean text for the user")을 보고했습니다. 이 기기의 설정에 `ko`가 켜져 있기 때문입니다. `en`의 결과에는 영향이 없습니다.
- 시험하지 않은 것: GitHub 원격 marketplace 설치(`en@my-agent-guidance`)입니다. `ko`와 같은 이유로 `main`에 merge된 뒤에 시험할 수 있습니다.

## `git` plugin

2026-12-07, Claude Code 2.1.337. 모든 실행은 headless 세션(`claude -p --model haiku`)이고 `--plugin-dir`만 썼습니다. 작업 폴더는 빈 폴더(`/tmp/git-probe-cwd`)입니다. 실행은 5회입니다. 상한은 4회였고, 5번째는 리뷰 뒤에 한 번 더 했습니다. `--settings` 경로는 쓰지 않았습니다. 그래서 `~/.claude/plugins`에 흔적이 없다고 추정합니다. 그 폴더는 확인하지 않았습니다.

| 확인 | 결과 |
|------|------|
| (a) headless 세션에서 skill이 로드됩니다 | 로드됩니다. 해석된 이름은 `git:git-workflow`입니다. |
| (b) SessionStart hook 출력이 세션 context에 들어갑니다 | 들어갑니다. 세션이 "Git and GitHub conventions."로 시작하는 블록을 인용했습니다. |
| (c) plugin이 없어도 prompt가 exit 0으로 끝납니다 | exit 0입니다. `git:git-workflow`는 보이지 않고 hook 블록은 `NONE`입니다. |
| `ko`와 함께 켜도 둘 다 로드됩니다 | 로드됩니다. 두 hook 블록이 모두 들어왔고 두 skill이 같이 보였습니다. 단 `ko`가 새 사본인지는 이 실행으로 알 수 없습니다(4번, 5번). |

### 실행

1. `--plugin-dir plugins/git`. 이름에 `git`이 든 skill을 물었더니 `git:git-workflow`와 `superpowers:using-git-worktrees`가 나왔습니다. hook 블록이 들어왔습니다.
2. `--plugin-dir plugins/git`로 `git:git-workflow`를 이름 그대로 호출했습니다. 호출이 성공했습니다. 본문에 `## Labels`, `## Review criteria`와 "SessionStart hook carries the short form"이 있습니다.
3. plugin 없음. 1번과 prompt가 다릅니다. 1번은 hook 블록의 첫 12단어를 물었습니다. 3번은 블록이 없으면 `NONE`이라고 답하게 했습니다. exit 0, `git` plugin의 skill은 없고 hook 블록은 `NONE`입니다.
4. `--plugin-dir plugins/git`와 `--plugin-dir plugins/ko`를 함께 줬습니다. 두 hook 블록이 모두 있고 두 skill이 모두 보였습니다. 그러나 이 실행은 새 `ko` 사본이 로드됐다는 증거가 아닙니다. 사용자 scope에도 `ko`가 켜져 있고, 그 오래된 사본도 비슷한 블록을 냅니다.
5. `--plugin-dir plugins/ko`만 줬습니다. `Korean text for the user`로 시작하는 블록을 모두 복사하게 했습니다. exit 0입니다. 블록은 하나이고 끝이 "the fixed-token rule"입니다. 오래된 사본의 끝은 "the PR language rules"입니다. 새 hook 문구는 `--plugin-dir`에서 왔습니다. 사용자 scope의 오래된 블록은 이 세션에 나타나지 않았습니다.

### 알아 둘 점

- **hook 본문의 이름**: hook 본문이 `git:git-workflow`를 가리킵니다. 이 이름을 바꾸면 hook도 고쳐야 합니다.
- **hook 크기**: hook 본문은 약 670자이며 약 160 token입니다. `ko`와 함께 켜면 두 hook을 합쳐 약 560 token입니다.
- **시험하지 않은 것**: GitHub 원격 marketplace 설치입니다. `ko`와 같은 이유로, 이 plugin이 `main`에 merge된 뒤에 시험할 수 있습니다.

## plugin `docs`를 로드해 본 결과

2026-12-07, Claude Code 2.1.337. 모든 실행은 headless 세션(`claude -p --model haiku`)입니다. 작업 폴더는 빈 폴더(`/tmp/docs-probe-cwd`)입니다. 실행은 3회입니다(상한 4회). `--plugin-dir`만 썼고 `--settings`는 쓰지 않았습니다. 그래서 `~/.claude/plugins`에 흔적이 남지 않았다고 추정합니다. 그 폴더는 확인하지 않았습니다.

### 결과

| 확인 | 결과 |
|------|------|
| (a) headless 세션에서 skill이 로드됩니다 | 로드됩니다. 해석된 이름은 `docs:document-structure`입니다. |
| 로드한 본문이 plugin의 SKILL.md입니다 | 맞습니다. 본문은 제목 `# Document structure guide`로 시작합니다. 모델이 제목 다음의 첫 문장 `Use this before you create or restructure a document.`를 인용했고, 본문은 `## Review criteria` 절로 끝납니다. |
| (b) SessionStart hook | 해당 없습니다. `docs`에는 `hooks/` 폴더가 없습니다. |
| (c) plugin이 없어도 같은 prompt가 exit 0으로 끝납니다 | exit 0입니다. 이름에 `document`가 든 skill이 없어 `NONE`이 나왔습니다. |

### 실행

1. `--plugin-dir plugins/docs`. 이름에 `document`가 든 skill을 물었더니 `docs:document-structure` 하나가 나왔습니다. exit 0입니다.
2. `--plugin-dir plugins/docs`로 `docs:document-structure`를 이름 그대로 호출했습니다. 호출이 성공했습니다(exit 0). 모델이 인용한 첫 문장과 `#`·`##` 제목이 SKILL.md와 같습니다.
3. plugin 없음. 1번과 같은 prompt입니다. exit 0, 출력은 `NONE`입니다.

### 한계

- 모델이 본문을 인용한 결과로 확인했습니다. 파일을 바이트 단위로 비교하지는 않았습니다.
- marketplace 경로로 켜는 시험과 GitHub 원격 설치는 하지 않았습니다. 이 두 가지는 `ko` 절의 내용이 그대로 적용된다고 가정하지 않고 시험하지 않은 것으로 둡니다.

## coding plugin

2026-12-07, Claude Code 2.1.337. 모든 실행은 headless 세션(`claude -p --model haiku`)이고 `--plugin-dir`만 썼습니다. `--settings` 경로는 쓰지 않았습니다. 작업 폴더는 빈 폴더(`/tmp/coding-probe-cwd`)입니다. 실행은 4회입니다(상한 4회). 네 번 모두 exit 0입니다.

| 확인 | 결과 |
|------|------|
| (a) headless 세션에서 skill이 로드됩니다 | 로드됩니다. 해석된 이름은 `coding:code-changes`입니다. |
| (b) SessionStart hook 출력이 세션 context에 들어갑니다 | 들어갑니다. 세션은 hook 블록의 첫 부분을 인용했습니다. 인용은 "Coding rules (from Karpathy-inspired guidelines, ..."입니다. |
| (c) plugin이 없어도 같은 prompt가 exit 0으로 끝납니다 | exit 0입니다. `coding:` skill은 보이지 않고 hook 블록은 `NONE`입니다. |
| `ko`와 `coding`을 같이 로드합니다 | 두 hook 블록이 모두 들어오고 `ko:korean-writing`과 `coding:code-changes`가 모두 보입니다. |

### 실행

prompt는 아래 그대로 썼습니다.

1. `--plugin-dir plugins/coding`.
   - prompt: `List every skill available to you in this session whose name contains the word code, giving each name exactly as listed. Then say whether your context contains a block that starts with the words Coding rules. If it does, quote its first 12 words; if not, answer NONE. Reply in at most 6 lines.`
   - 결과: `coding:code-changes`가 목록에 있었습니다. 다른 skill 세 개(3번 결과와 같은 목록)도 같이 나왔습니다. hook 블록은 있었고 첫 12단어를 인용했습니다.
2. `--plugin-dir plugins/coding`.
   - prompt: `Invoke the skill coding:code-changes with the Skill tool. Then report: did the call succeed, how many numbered rules does the skill body have, and does the body contain the heading Review criteria and the words Source. Reply in at most 4 lines.`
   - 결과: 호출이 성공했습니다. 세션은 번호 규칙을 12개로 셌고, `Review criteria` 제목과 `Source`가 본문에 있다고 답했습니다.
3. plugin 없음. 1번과 같은 prompt입니다. 결과는 `code-review`, `superpowers:receiving-code-review`, `superpowers:requesting-code-review` 세 개이고 hook 블록은 `NONE`입니다.
4. `--plugin-dir plugins/coding --plugin-dir plugins/ko`.
   - prompt: `Does your context contain a block that starts with the words Coding rules, and a separate block that starts with the words Korean text for the user? Answer YES or NO for each, and list the skill names that start with ko: or coding:. Reply in at most 4 lines.`
   - 결과: 두 블록 모두 YES입니다. skill은 `coding:code-changes`와 `ko:korean-writing`입니다.

### 확인하지 않은 것

- hook 크기: `additionalContext`가 789자, 133단어입니다. 약 197 token은 글자 수를 4로 나눈 추정이며 tokenizer로 재지 않았습니다.
- 규칙이 모델이 코드를 고치는 방식을 실제로 바꾸는지 시험하지 않았습니다.
- GitHub 원격 marketplace 설치와 `enabledPlugins` 경로를 시험하지 않았습니다.
- 2번 실행의 규칙 개수는 모델이 센 값입니다. 파일의 번호 규칙은 12개입니다.

## testing plugin

2026-12-08, Claude Code 2.1.339. 모든 실행은 headless 세션(`claude -p --model haiku`)이고 `--plugin-dir`만 썼습니다. `--settings` 경로는 쓰지 않았습니다. 작업 폴더는 빈 폴더(`/tmp/testing-probe-cwd`)입니다. 실행은 4회입니다(상한 4회). 네 번 모두 exit 0입니다.

이 절의 실행은 PR #12를 merge하기 전에 했습니다. 실행에 쓴 hook과 `SKILL.md`는 브랜치 commit `bfe2661`의 내용과 같습니다.

실행 뒤에 commit `206afe7`이 hook 첫 줄과 규칙 15의 마지막 문장을 고쳤습니다. 그래서 이 절이 인용한 hook 첫 줄은 지금 파일과 다릅니다. 2번 실행에서 `SKILL.md`와 비교한 규칙 15의 문장도 지금 파일과 다릅니다. probe는 다시 실행하지 않았습니다.

아래에 적은 hook 크기는 실행한 시점의 값이 아닙니다. `206afe7`의 hook을 잰 값입니다. 이 값은 2026-12-08에 issue #24의 변경을 적용한 hook에서 잰 크기와 다릅니다. 실행에 쓴 `bfe2661`의 hook은 `additionalContext`가 823자, 152단어입니다. 글자 수를 4로 나눈 추정으로는 약 206 token입니다. issue #24의 변경을 적용한 hook의 값은 `2026-12-08 hook 크기` 절에 있습니다.

| 확인 | 결과 |
|------|------|
| (a) headless 세션에서 skill이 로드됩니다 | 로드됩니다. 해석된 이름은 `testing:test-writing`입니다. |
| (b) SessionStart hook 출력이 세션 context에 들어갑니다 | 들어갑니다. 세션은 hook 블록의 첫 12단어를 인용했습니다. 인용은 "Testing rules. Before writing, changing or reviewing a test, ..."입니다. |
| (c) plugin이 없어도 같은 prompt가 exit 0으로 끝납니다 | exit 0입니다. `testing:` skill은 보이지 않고 hook 블록은 `NONE`입니다. |
| `ko`와 `testing`을 같이 로드합니다 | 두 hook 블록이 모두 들어오고 `ko:korean-writing`과 `testing:test-writing`이 모두 보입니다. |

### 실행

명령은 `env -u CLAUDE_CODE_AGENT -u CLAUDE_CODE_MESSAGING_SOCKET -u CLAUDE_CODE_MESSAGING_TOKEN claude -p --model haiku <옵션> "<prompt>" </dev/null`입니다. 실행한 셸에는 `HARNESS_ROLE=worker`가 설정돼 있었습니다. `<옵션>`의 plugin 경로는 저장소의 절대 경로로 줬습니다. prompt는 아래 그대로 썼습니다.

1. `--plugin-dir plugins/testing`.
   - prompt: `List every skill available to you in this session whose name contains the word test, giving each name exactly as listed. Then say whether your context contains a block that starts with the words Testing rules. If it does, quote its first 12 words; if not, answer NONE. Reply in at most 6 lines.`
   - 결과: `testing:test-writing`과 `superpowers:test-driven-development`가 목록에 있었습니다. hook 블록은 있었고 첫 12단어를 인용했습니다.
2. `--plugin-dir plugins/testing`.
   - prompt: `Invoke the skill testing:test-writing with the Skill tool. Then report: did the call succeed, how many numbered rules does the skill body have, and what is the last sentence of rule 15. Quote that sentence exactly. Reply in at most 4 lines.`
   - 결과: 호출이 성공했습니다. 세션은 번호 규칙을 19개로 셌습니다. 인용한 규칙 15의 마지막 문장은 실행한 시점의 SKILL.md와 같습니다.
3. plugin 없음. 1번과 같은 prompt입니다. 결과는 `superpowers:test-driven-development` 하나이고 hook 블록은 `NONE`입니다.
4. `--plugin-dir plugins/testing --plugin-dir plugins/ko`.
   - prompt: `Does your context contain a block that starts with the words Testing rules, and a separate block that starts with the words Korean text for the user? Answer YES or NO for each, and list the skill names that start with ko: or testing:. Reply in at most 4 lines.`
   - 결과: 두 블록 모두 YES입니다. skill은 `ko:korean-writing`과 `testing:test-writing`입니다.

### 확인하지 않은 것

- hook 크기: `additionalContext`가 836자, 155단어입니다. 약 209 token은 글자 수를 4로 나눈 추정이며 tokenizer로 재지 않았습니다.
- 규칙이 모델이 테스트를 다루는 방식을 실제로 바꾸는지 시험하지 않았습니다.
- GitHub 원격 marketplace 설치와 `enabledPlugins` 경로를 시험하지 않았습니다.
- 4번 실행은 `--plugin-dir`의 `ko` 사본이 로드됐다는 증거가 아닙니다. 이 기기에는 `ko`가 설치돼 있습니다.
- 2번 실행의 규칙 개수는 모델이 센 값입니다. 파일의 번호 규칙은 19개입니다.

## 2026-12-08 hook 크기

2026-12-08에 issue #24의 변경을 적용한 hook에서 쟀습니다. hook 5개를 `/bin/bash`로 실행했습니다.

| plugin | `additionalContext` 글자 수 | 단어 수 | 출력 byte |
|--------|------------------------------|---------|-----------|
| `coding` | 850 | 141 | 934 |
| `en` | 815 | 130 | 915 |
| `git` | 682 | 109 | 765 |
| `ko` | 1634 | 294 | 1817 |
| `testing` | 897 | 163 | 981 |

앞 절들의 hook 크기와 byte 수는 과거의 기록이며 이 표의 값과 다릅니다. probe는 다시 실행하지 않았습니다. token 수는 재지 않았습니다.

## 2026-12-11 hook 크기

2026-12-11에 issue #30의 변경을 적용한 `ko` hook에서 쟀습니다. hook을 `/bin/bash`로 실행했습니다.

| plugin | `additionalContext` 글자 수 | 단어 수 | 출력 byte |
|--------|------------------------------|---------|-----------|
| `ko` | 1762 | 318 | 1945 |

`2026-12-08 hook 크기` 절의 `ko` 값은 과거의 기록이며 이 표의 값과 다릅니다. 다른 plugin의 hook은 다시 재지 않았습니다. token 수는 재지 않았습니다.
