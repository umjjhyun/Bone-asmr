# Bone ASMR Simulator (도수치료 ASMR)

한의원의 도수치료 의사가 되어 환자의 아픈 곳을 찾고 교정하는 1인칭 로블록스 게임.

## 바로 해보기
1. `BoneASMR.rbxlx` 를 Roblox Studio 로 연다
2. **Play** (F5)

맵, 한의원, 환자 NPC 는 전부 스크립트가 실행될 때 자동으로 만들어진다.

## 조작
| 장면 | 조작 |
|---|---|
| 한의원 | WASD 이동, 진료 침대 옆에서 **E** → 맨 앞 환자 진료 |
| 아픈 곳 찾기 | 돋보기를 움직여 찾기 (붉어질수록 가까움), 클릭으로 선택. 모바일은 끌다가 떼기 |
| 교정 | **Fix** 버튼 → 마우스/화면을 꾹 눌러 원을 키우고 초록 구간에서 놓기 |

## 개발 (Rojo)
`rojo serve` 후 스튜디오 Rojo 플러그인으로 연결. Rojo 없이 쓸 때는 `src` 를 고친 뒤
`python3 tools/build_place.py` 로 `BoneASMR.rbxlx` 를 다시 만든다.

참고 자료: `docs/sketches/`(스케치), `docs/prototype/index.html`(웹 프로토타입)
