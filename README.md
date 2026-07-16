# U Cylinder Diameter Adjust KR

3ds Max의 Editable Poly에서 선택한 원통형 버텍스 링을 측정하고 목표 지름으로 맞추는 MaxScript입니다.

현재 배포 상태는 `v0.2.0-beta`입니다. 원본을 변경하지 않고 별도 배포용 파일로 개선한 시험 배포본입니다.

## 주요 기능

- 버텍스 2개의 거리를 지름으로 측정
- 선택한 원통형 버텍스 링의 평균 지름 측정
- 목표 지름을 입력해 한 개 이상의 선택 링을 일괄 보정
- Vertex, Edge, Border 선택을 버텍스 링으로 변환해 처리
- 적용 작업을 3ds Max Undo 기록에 포함
- 닫힌 링이 아닌 선택은 변경 전에 차단
- Scale 100%가 아니거나 Modifier Stack이 있으면 안내 후 차단
- 전체 버텍스 위치를 먼저 계산하고, 적용 도중 실패하면 원래 위치 복원 시도

## 지원 환경

- 검증 완료: 3ds Max 2023.3 Update (`25.3.0.3640`)
- 대상: Modifier Stack이 없는 Editable Poly 오브젝트
- 외부 플러그인: 필요 없음

다른 3ds Max 버전은 아직 검증하지 않았습니다. Edit Poly 등 Modifier Stack이 있는 오브젝트는 안전을 위해 지원하지 않습니다.

## 실행 방법

1. `U_CylinderDiameterAdjust_KR_v0_2_0_Beta.ms`를 내려받습니다.
2. 3ds Max에서 `Scripting > Run Script...`를 선택합니다.
3. 내려받은 스크립트를 실행합니다.
4. `원통 지름 변경 v0.2.0-beta` 창이 열리는지 확인합니다.

현재 시험 배포본은 설치형 매크로가 아니므로 매 실행 시 스크립트를 직접 실행합니다.

### 다운로드 파일 구분

- 일반 사용자는 GitHub Releases의 **Assets**에 첨부된 `U_CylinderDiameterAdjust_KR_v0_2_0_Beta.ms` 파일을 내려받으십시오.
- GitHub가 자동 제공하는 `Source code (zip)`과 `Source code (tar.gz)`는 개발자용 저장소 사본입니다. 실행에 필요하지 않은 `.github`, `tools`, `docs` 파일도 포함됩니다.
- `.github`의 워크플로와 `tools`의 검사 스크립트는 배포 전 점검용이며, 3ds Max에 설치하거나 실행할 필요가 없습니다.

## 사용 방법

### 지름 측정

1. Editable Poly 오브젝트 하나를 선택합니다.
2. 오브젝트 Scale이 X/Y/Z 모두 100%이고 Modifier Stack이 없는지 확인합니다.
3. Vertex 모드에서 마주 보는 버텍스 2개 또는 완전히 닫힌 원통 링을 선택합니다.
4. `현재 측정`을 누릅니다.

### 지름 변경

1. 변경할 원통의 완전히 닫힌 링 하나를 Vertex, Edge 또는 Border 모드에서 선택합니다.
2. `목표 지름`을 입력합니다.
3. `링 일괄 적용`을 누릅니다.
4. 결과가 예상과 다르면 즉시 Undo합니다.

## 주의사항

- 작업 전 파일을 저장하고 복제 오브젝트에서 먼저 테스트하는 것을 권장합니다.
- 불완전하거나 닫히지 않은 링 선택은 적용하지 않습니다.
- Scale이 100%가 아니면 Reset XForm 후 Editable Poly로 변환한 복제본에서 사용하십시오.
- Skin, Morph, Edit Poly 등 Modifier Stack이 있으면 복제본을 만들고 Collapse한 뒤 사용하십시오.
- 비평면 링은 평균 중심축과 평균 반지름을 기준으로 보정되므로 결과를 확인해야 합니다.

## 테스트 결과

3ds Max 2023 배치 테스트에서 16개 버텍스 원통 링의 지름을 `20.0`에서 `30.0`으로 변경했습니다. 불완전 링, 비정상 Scale, Modifier Stack 차단도 통과했습니다. 자세한 내용은 [테스트 보고서](docs/TEST_REPORT.md)를 참고하십시오.

## 사용자 정의 자동 검사

Push 또는 Pull Request가 생성되면 GitHub Actions에서 이 저장소 전용 검사 스크립트를 실행해 다음 항목을 자동 점검합니다.

- UTF-8 인코딩과 손상 문자
- 괄호, 대괄호, 중괄호, 문자열, 블록 주석의 기본 구조
- 버전 상수와 파일 헤더 버전 일치 여부
- 3ds Max 2023 대상 표기
- 로컬 절대 경로와 사설 네트워크 주소
- 토큰, 비밀키와 내부 프로젝트 식별자 형태
- 외부 프로세스, 파일 삭제 및 씬 저장·로드 등 검토가 필요한 MaxScript API
- 이전 버전의 `HOTFIX` 주석 잔존 여부

로컬에서도 저장소 루트에서 다음 명령으로 동일한 검사를 실행할 수 있습니다.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ./tools/Test-MaxScriptRelease.ps1
```

이 검사는 GitHub Actions에서 실행되는 사용자 정의 기본 안전망이며 GitHub 또는 Autodesk의 공식 인증 검사가 아닙니다. 3ds Max 문법 전체와 실제 모델 편집 결과도 보증하지 않으므로, 배포 전 3ds Max 2023 실행 테스트는 별도로 진행해야 합니다.

## 피드백 작성 항목

- 3ds Max 버전
- 오브젝트 종류와 선택 모드
- 선택한 링의 버텍스 수
- 입력한 목표 지름
- 기대 결과와 실제 결과
- 오류 메시지 또는 재현 가능한 간단한 장면

사내 프로젝트명, 서버 경로, 고객 데이터가 포함된 화면이나 파일은 공개 저장소에 첨부하지 마십시오.

## 라이선스 상태

외부 공개 라이선스는 아직 결정되지 않았습니다. 현재 파일은 시험 평가용입니다. 자세한 내용은 [NOTICE](NOTICE.md)를 확인하십시오.
