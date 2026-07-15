# 테스트 보고서

## 대상

- 파일: `U_CylinderDiameterAdjust_KR_v0_2_0_Beta.ms`
- 기준 원본: `E:/U_Script/U_CylinderDiameterAdjust_KR.ms` (변경 없음)
- 시험 배포 패키지: `v0.2.0-beta`
- 테스트 날짜: 2026-07-15

## 환경

- Autodesk 3ds Max 2023.3 Update
- 제품 버전: `25.3.0.3640`
- 실행 방식: 별도 `3dsmaxbatch.exe` 프로세스
- 외부 장면 파일: 사용하지 않음

## 자동 테스트 절차

1. 반지름 `10.0`, 높이 `20.0`, 16 Sides 원통 생성
2. Editable Poly 변환
3. 상단 링 버텍스 16개 선택
4. 현재 지름 측정
5. 목표 지름 `30.0` 적용
6. 변경 후 지름 재측정
7. 링에서 버텍스 1개를 제외해 불완전 링 거부 확인
8. Scale `[2,1,1]` 오브젝트 감지 확인
9. Bend Modifier가 있는 오브젝트 감지 확인

## 결과

```text
PASS | version=0.2.0-beta | cleanRing=true | partialRingGuard=true | scaleGuard=true | modifierGuard=true | before=20.0 | after=30.0 | selected=16
```

- 배포용 스크립트 직접 로드: 통과
- 컴파일 오류: 없음
- 런타임 예외: 없음
- 기본 링 측정: 통과
- 지름 변경: 통과
- 변경 후 재측정: 통과
- 불완전 링 거부: 통과
- 비정상 Scale 감지: 통과
- Modifier Stack 감지: 통과

## 아직 확인하지 않은 항목

- 여러 개의 분리된 링 동시 적용
- Edge/Border 선택 변환
- 여러 링이 연결된 복합 선택
- 비평면 링 결과 품질
- 적용 도중 강제 오류 발생 시 자동 복원 경로
- 대규모 메시 성능
- 다른 3ds Max 버전

정식 공개 전 위 항목을 수동 테스트 체크리스트로 추가하는 것을 권장합니다.
