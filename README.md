# Heart-chop

## AutoCoder: 스스로 코딩하는 맥 화면보호기

화면을 둘로 나눠, 생각하고 코드를 쓰고 테스트하고 고치는 과정을 끝없이 보여줍니다.

```
 THINKING  Running Log Analyzer│ BUILD  app/models.py      ████░░░░  34%
                               │
 › The logs keep growing, but  │   12  @dataclass(frozen=True)
   am I getting faster?        │   13  class Run:
 › Python it is.█              │   14      route: str
───────────────────────────────│   15      distance: float
 SYSTEM                        │   16      id: str = field(
 CPU   ███░░░░░░░  23.1 %      │   17          default_factory=lambda: uu█
 MEM   ██████░░░░  9.8 / 16 GB │
```

화면에 나오는 글은 모두 영문입니다.

- 왼쪽 위: 제작 의도와 판단 과정
- 왼쪽 아래: 이 맥의 실제 CPU, 메모리, 스왑, 부하, 네트워크 (1초마다 갱신)
- 오른쪽: 코드 작성, 테스트 실패와 수정, 빌드 로그

코드는 미리 준비한 주제 12개와 기술 구성 3개를 조합해 보여주는 연출입니다.
실제로 파일을 만들거나 프로그램을 실행하지 않으며, 인터넷도 쓰지 않습니다.

### 설치 (macOS 12 이상)

Apple 개발 도구가 없다면 먼저 설치합니다.

```bash
xcode-select --install
```

이 폴더에서 실행합니다.

```bash
./install.sh
```

시스템 설정의 화면보호기 목록에서 **AutoCoder** 를 선택하면 끝입니다.

| 명령 | 하는 일 |
|---|---|
| `./install.sh preview` | 설치하지 않고 창으로 미리 보기 |
| `./install.sh uninstall` | 제거 |

### 바꾸고 싶을 때

| 바꿀 것 | 위치 |
|---|---|
| 속도 | `Sources/AutoCoderCore/Director.swift` 의 `codeRate`, `thoughtRate` |
| 색 | `Sources/Mac/AutoCoderView.swift` 의 `palette` |
| 주제 | `Sources/AutoCoderCore/Projects.swift` 의 `Domain.all` |
| 코드 내용 | `Sources/AutoCoderCore/Stacks.swift` |

바꾼 뒤 `./install.sh` 를 다시 실행하면 반영됩니다.
