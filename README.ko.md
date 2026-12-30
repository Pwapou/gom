<img src="docs/icon.png" width="92" alt="귤을 올린 곰">

# gom

[English](README.md) · [Français](README.fr.md) · 한국어

**필요한 시간만큼만 Mac을 깨워 두세요.** `gom`(곰)은 메뉴 막대에 상주하며 Mac이 왜 잠자기에 들지 않는지 명확히 보여 주는 초경량 macOS 유틸리티입니다. 외부 의존성 없이 순수 Objective-C와 App Sandbox로 제작되었으며, macOS 언어에 따라 한국어·영어·프랑스어를 지원합니다.

[웹사이트](https://pwapou.github.io/gom/ko/) · [릴리스](https://github.com/Pwapou/gom/releases) · [변경 기록](CHANGELOG.md) · [아키텍처](ARCHITECTURE.md) · [보안](SECURITY.md) · [기여 안내](CONTRIBUTING.md)

![Finder 규칙으로 활성화된 gom 패널](docs/panel.png)

## 왜 gom인가요?

| | gom | `caffeinate` | 일반 잠자기 방지 앱 |
| --- | --- | --- | --- |
| **용량** | 순수 Objective-C, 외부 의존성 없음, 약 380 KB 유니버설 DMG | 내장 CLI | 보통 15–50+ MB |
| **샌드박스 및 개인정보** | App Sandbox + Hardened Runtime, 네트워크 접근 없음, 선택적 프로세스 신호 | CLI 전용 | 비샌드박스 / 전체 프로세스 스캔이 흔함 |
| **투명성** | 잠자기 방지의 정확한 이유를 메뉴 막대 패널에 표시 | 터미널 전용 | 앱마다 다름 |
| **자동화** | 실행 중인 앱, 터미널 작업(`gom-run`), 다운로드 폴더, 타이머, 전원 조건 | CLI 옵션 | 더 다양한 규칙(일정, 프로필 등) |
| **라이선스** | CC0 1.0 (퍼블릭 도메인) | 독점 | 독점 / 혼합 |

## 설치 및 첫 실행

**macOS 13(Ventura) 이상**(**유니버설 바이너리: Apple Silicon 및 Intel**)이 필요합니다. Developer ID 인증서가 설정되지 않은 배포본은 Apple 공증 없이 로컬 서명되어 있습니다. 다운로드한 앱을 macOS가 차단하면 Gatekeeper를 끄지 말고 직접 소스에서 빌드하세요.

같은 릴리스에서 `gom.dmg`와 `SHA256SUMS`를 내려받은 뒤 `shasum -a 256 -c SHA256SUMS`로 무결성을 검증하세요. 이전 버전을 종료하고 DMG를 열어 `gom`을 응용 프로그램 폴더로 끌어다 놓은 다음 실행합니다.

처음 실행하면 `gom`은 시간 제한 없이 시스템 잠자기를 방지합니다. 화면 켜 두기는 선택 사항입니다. **Option + 클릭**으로 상태를 전환할 수 있으며, **오른쪽 클릭**은 항상 패널을 엽니다. 타이머가 설정된 세션은 `+15분` 버튼으로 연장할 수 있고, 곰 주위의 링이 남은 시간을 나타냅니다.

카메라 노치가 있는 MacBook에서 **⌘ + 드래그**로 옮긴 아이콘 위치는 재실행 후에도 유지됩니다. 메뉴 막대가 가득 차 아이콘이 노치 뒤에 가려지면 `gom`이 자동으로 제어 창을 열며, 응용 프로그램 폴더나 Spotlight에서 `gom`을 다시 실행해 언제든지 열 수 있습니다.

### Homebrew로 설치

이 저장소는 서드파티 탭으로도 동작합니다. 설치 전에 [cask](Casks/gom.rb)를 확인하세요. 응용 프로그램 폴더에 이미 `gom`이 있다면 중복 설치를 피하세요.

```sh
brew tap pwapou/gom https://github.com/Pwapou/gom.git
brew install --cask pwapou/gom/gom
```

cask는 `gom-run`도 함께 설치하므로 아래의 별칭 설정이 필요 없습니다. Homebrew는 DMG와 동일한 앱이 담긴 `gom.zip`의 SHA-256을 검증합니다. 업데이트할 때는 `gom`을 종료한 뒤 `brew upgrade --cask pwapou/gom/gom`을 실행하세요.

### 소스에서 직접 빌드

Apple 명령어 라인 도구와 Python 3이 설치된 Mac에서 저장소 루트에서 다음 명령을 실행하세요.

```sh
sh work/test.sh
sh work/build.sh
sh work/disk.sh
sh work/verify.sh
open outputs
```

기본적으로 `build.sh`와 `disk.sh`는 `outputs/`의 기존 결과물을 덮어쓰지 않습니다. 덮어쓰려면 `GOM_OVERWRITE=1`을 전달하세요. Developer ID 인증서가 있다면 `GOM_SIGN_IDENTITY`를 설정한 뒤 `sh work/notarize.sh`로 공증할 수 있습니다([ARCHITECTURE.md](ARCHITECTURE.md) 참고). 실행 중인 인스턴스의 CPU/메모리 사용량은 `sh work/bench.sh`로 측정할 수 있습니다.

## 자동화 규칙 설정

![예시 앱과 프로세스 규칙이 표시된 자동화 탭](docs/settings.png)

**설정 → 자동화**에서 원하는 항목을 켜고 규칙을 추가하세요. 등록된 규칙은 목록으로 표시되며 **삭제** 버튼이나 Delete 키로 제거할 수 있습니다. 항목을 꺼도 목록은 유지됩니다. 위 스크린샷의 항목은 기본 설정이 아닙니다.

- **실행 중인 앱**은 선택한 앱의 번들 식별자를 추적합니다(백그라운드 포함). 창을 닫아도 앱이 종료되지 않으면 유지됩니다. 항상 켜져 있는 Finder는 피하는 것이 좋습니다.
- **실행 중인 프로세스**는 아래의 선택적 도구 `gom-run`을 사용합니다. 실행 파일 이름은 대소문자를 구분합니다.
- **다운로드**(일반 탭)는 사용자가 읽기 전용으로 허용한 폴더를 감시합니다. 최근 2분 내에 수정된 `.crdownload`, `.part`, `.opdownload`, `.download` 항목이 있으면 다운로드 중으로 판단합니다. 느리거나 중단되었거나 지원하지 않는 확장자의 전송은 감지되지 않을 수 있습니다.

첫 번째로 일치하는 규칙이 시간 제한 없는 수동 세션을 대체합니다. 하나의 규칙만 일치해도 활성화됩니다. 수동으로 끄거나 타이머가 끝나면 일치하는 모든 활동이 끝날 때까지 자동 감지가 일시 중지됩니다. 전원 제한은 모든 규칙보다 우선하며, 진행 중인 수동 세션을 취소하지만 전원 조건이 복구되면 자동화 규칙은 다시 활성화됩니다. 화면 켜 두기는 세션 종료 시 항상 해제됩니다.

### 터미널에서 `gom-run` 사용하기

`gom`은 엄격한 샌드박스 안에서 실행되며 시스템 프로세스를 스캔하거나 명령 인수를 읽지 않습니다. 원하는 터미널 작업만 알리려면 개인 로컬 폴더를 초기화하고 셸 별칭을 설정하세요.

```sh
alias gom-run='/Applications/gom.app/Contents/Resources/gom-run'
gom-run --init
```

**설정 → 자동화**에서 **gom-jobs 연결…**을 클릭해 `~/gom-jobs` 폴더를 선택하고 `python3`를 추가한 뒤 **실행 중인 프로세스**를 켜세요. 이후 아래 두 모드 중 하나를 사용합니다.

```sh
# 특정 명령 하나를 감싸서 실행
gom-run python3 my_script.py

# 또는 Ctrl+C로 종료할 때까지 현재 사용자의 해당 프로세스 전체 감시
gom-run --watch python3
```

감시 모드는 `pgrep`이 보고하는 정확한 프로세스 이름과 일치시키며 실행 상태를 유지해야 합니다. 아주 짧은 작업은 점검 주기 사이에 끝날 수 있습니다. 오래된 신호는 18초 뒤 무시되며, `gom-run`은 시작 시 60초 이상 방치된 마커와 폴더를 자동으로 정리합니다. 명령 인수는 저장되지 않고 빈 임시 하트비트 파일만 기록됩니다. 첫 1초부터 잠자기를 막아야 한다면 수동 타이머를 시작하세요.

## 프로젝트

[아키텍처 및 한계](ARCHITECTURE.md) · [macOS CI](https://github.com/Pwapou/gom/actions) · [이슈 제보](https://github.com/Pwapou/gom/issues)

코드, 문서 및 일러스트레이션은 [CC0 1.0 Universal](LICENSE)에 따라 퍼블릭 도메인으로 공개됩니다.
