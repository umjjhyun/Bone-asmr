# Bone ASMR Simulator (도수치료 ASMR) — Roblox 프로젝트

한의원의 도수치료 의사가 되어 환자의 아픈 곳을 찾고, 뼈 소리와 손맛으로 교정하는 1인칭 ASMR 시뮬레이터.
최종 플랫폼은 **Roblox**. `docs/prototype/index.html`은 웹으로 만든 동작 시안이며, 이를 거의 그대로 Roblox로 옮기는 것이 목표.
`docs/sketches/`에 사용자가 직접 그린 스케치 6장이 있음 (sketch-01 ~ 06, 순서대로 시작화면, 한의원 1인칭, 환자 대사, 아픈 곳 찾기, 교정).

## 게임 흐름 (프로토타입과 동일하게 구현)
1. 시작/로딩: 부러진 뼈 두 개 + 스파크, 로딩바 → 시작 버튼 → 큰 크랙음
2. 한의원(1인칭): 간판 「한의원」, 한약장, 환자 5명 줄서기, 안내 메시지 「당신은 도수치료 의사입니다. 환자를 치료하세요.」
3. 진찰: 환자가 증상을 말함 (예: 「다리가 아파요」 / "My leg hurts.")
4. 아픈 곳 찾기: 돋보기로 탐색. 정답과 가까울수록 붉어지고 박동음이 빨라짐. 정답 클릭 → 빨간 점선, 오답 → 빨간 X, 환자 「아얏!」, 실수 +1
5. 교정(Fix): 마우스를 꾹 눌러 압력 링을 채우고 초록 구간에서 놓음. 오른쪽 세로 게이지는 뼈 정렬도(아래 빨강, 위 초록). 하단에 소리 파형
6. 결과: 환자 대사, 완벽/약함/실수 횟수 → 다음 환자 → 5명 완료 시 별 1~3개

## 조작 수치 (docs/prototype/index.html에서 그대로 가져옴 → src/shared/Config.lua)
- 정렬 오차 시작값 TH0 = 24도 (±8% 랜덤), 0.6도 이하면 완치
- 압력(tension) 증가: dt * (0.42 + 0.28 * tension), 1.0 도달 시 자동 과압
- 판정: <0.35 너무 약함(변화 없음) / 0.35~0.68 약한 교정(-3.5도) / 0.68~0.88 완벽(-8.5도, 큰 크랙) / >0.88 과압(+3도, 비명, 실수+1)
- 오답 허용 반경 = 정답 반경 + 8px, 거리 힌트 heat = clamp(1 - (거리-반경)/300, 0, 1)
- 별점: 실수(과압+오답) 합계 <=2 → 3개, <=6 → 2개, 그 외 1개

## 환자 5명 (증상, 부위)
1 등산 다녀온 아저씨 / 다리가 아파요 / 무릎
2 야근하는 직장인 / 어깨가 안 올라가요 / 어깨
3 거북목 대학생 / 목이 뻣뻣해요 / 목
4 이사 도운 아주머니 / 허리가 끊어질 것 같아요 / 허리
5 축구하다 삐끗한 청년 / 발목이 시큰거려요 / 발목

## Roblox 구현 방향
- 1인칭: StarterPlayer 카메라 모드 1인칭 고정. 진찰/교정 때는 Camera를 Scriptable로 바꿔 침대 위 시점으로 전환
- 환자: R15 NPC. 보이지 않는 PainPoint 파트(+반경)로 정답 판정, 카메라 레이캐스트 + 거리로 heat 계산
- 교정 입력: UserInputService로 누름/뗌 감지, RunService.Heartbeat에서 압력 증가. 모바일은 터치 홀드
- UI: 압력 링은 UIStroke + UIGradient, 정렬 게이지는 세로 Frame + UIGradient
- 사운드: SoundGroup으로 마스터/효과음/앰비언트 분리, 관절 Attachment에 3D Sound. 크랙음은 3~4겹 + 변형 여러 개
- 서버/클라: 판정 결과는 RemoteEvent → 서버가 진행 상태 관리, 기록은 DataStore
- 오디오 에셋은 업로드 후 검수가 있으므로 직접 녹음/제작 권장

## 콘텐츠 안전
- 뼈/엑스레이는 만화체. 출혈, 장기 노출 등 고어 표현 금지
- 실제 의학 효능을 주장하는 문구 금지 (게임 연출일 뿐)

## 사용자가 정한 것 (2026-12)
- 3D 1인칭으로 만든다. 프로토타입과 똑같지 않아도 비슷하면 됨
- 오른쪽 게이지는 필수 아님 (지금은 하단에 '뼈 틀어짐/정렬 %' 텍스트만)
- 스케치의 「소리」는 소리가 난다는 뜻일 뿐 (파형 UI 불필요)
- 효과음: 프로토타입 Web Audio 소리를 `tools/render_sfx.js`(Playwright)로 WAV 렌더 → `assets/sfx/` → Open Cloud 로 업로드 → asset-permissions-api 로 게임(Universe 3345358655)에 Use 권한 부여(안 하면 AssetFetchStatus.Failure) → ID 는 Config.Sounds. 재생은 src/client/Sfx.lua
- 뼈소리 수집(도감): 8종(뚝/딱/우두둑/우드득/우드드덕/우그적/뿌드득/꾸드득)×3변형을 `tools/render_bones.js` 로 합성 → `assets/bones/` → 업로드+권한 → Config.BoneSounds. 환자마다 bones(종류 3개)가 있고 완벽한 교정 때 그중 하나가 나며 수집됨. 치료 끝나면 환자가 미니어처가 되어 왼쪽 아래 책(src/client/Collection.lua, 단축키 B)으로 빨려 들어감. 저장은 서버 DataStore(collection)
- 앞으로 키캡 환자, 왁뿌볼 환자, 버터슬랑이 환자 등 수집 욕구 생기는 환자 추가 예정 → Config.Patients 에 id/bones 추가
- 교정은 부위마다 다른 타이밍 미니게임 (src/client/fix/, Config.Patients[n].fix): 무릎 reflex(가로 바 중앙에 망치), 어깨 swing(망치가 뼈에 닿는 순간), 목 dial(도는 바늘이 초록 칸에), 허리 hold(꾹 누르기), 발목 beat(줄어드는 링 리듬). 판정/뼈소리/수집/상태는 fix/Common.lua 공통
- 1인용부터. 나중에 여러 명도 가능하게 (환자는 각 클라이언트에만 복제되는 구조라 서로 겹치지 않음)
- 멀티(2026-12): 서버 최대 15명(서버 크기는 Creator Dashboard 에서 직접 설정, API 키 권한 없음). 타이틀 뒤 역할 선택(src/client/RoleSelect.lua)
  - 의사 최대 3명(Config.MAX_DOCTORS), 한의원 3곳 Clinic1~3 (Config.clinicOffset/clinicLayout, x 간격 90). 의사마다 자기 한의원 배정, OPEN 이면 손님(NPC) + 다친 플레이어 환자 우선 진찰
  - 환자: src/client/PatientMode.lua. 마을(Town)의 숨은 위험 8종(Config.Hazards, 서버 src/server/Hazards.lua 가 물체+거리 판정) → 다치면 player 속성 Injury/InjuryTheta → 모든 클라이언트의 src/client/InjuryPose.lua 가 매 프레임 애니메이션 위에 관절 Transform 을 꺾음(Config.Joints[].bend/bendAxis, 치료하면 InjuryTheta 줄며 펴짐)+느리게 → 아무 한의원 침대 [E] 치료 받기 → 의사가 치료(TreatFx 로 뼈소리 중계) 또는 의사 없음/30초 지나면 셀프 교정 → Healed
  - 도감 탭: 🩺 의사 도감(NPC 5 + 치료한 플레이어 환자 hazard_xxx) / 🤕 환자 도감(다친 방법 8 + 내 뼈소리). 저장: collection / hazards / pbook
  - 위험요소 겉모습: Config.HazardAssets(무료 모델 id: 골대/공/바나나/자전거) → 서버 Hazards.lua 가 InsertService:LoadAsset 으로 불러와 크기/방향 맞춤(fit), 움직이는 건 followers 로 따라감. 실패 시 임시 도형 유지
  - 원격: ChooseRole, RequestBed, StartTreat, DoctorBusy, TreatFx, TreatDone, Notify(서버→클라: Injured/OnBed/DoctorStarted/SelfTreat/TreatFx/Healed/PatientWaiting/PatientLeft)

## 체험 위주로 전환 (2026-12-08 사용자 요청)
- 타이쿤(돈/업그레이드/보험/가게)은 일단 뺌: `Config.TYCOON = false`. 코드는 남아 있고 true 로 바꾸면 돌아옴
  - false 일 때: 💰/💎 안 줌(payFor 가 0), 가게·보험사 건물 안 지음, 지갑은 계급/XP 만, 침대 2개 + 2층 시술실 처음부터 있음, 모든 시술 계급 제한 없음
- 2층 시술실 (MapBuilder upstairs): 건물 전체 크기(x -30..30, z -40..10, 높이 14). 1층 왼쪽 벽 옆 실내 계단(indoorStairs, 구멍 HOLE x -30..-26 z -28.5..-12, 1층 천장 = floorWithHole). 침대 3 미용침 / 4 부항 / 5 뜸 은 뒤쪽 벽을 따라 (Config.BedTech, bedOffset x -12/4/20 z -30, FLOOR2=17.1). 앞쪽은 대기 공간(의자+탁자). 손님은 Config.upstairsPath(L.entry) 로 실내 계단을 걸어 올라옴
  - 조명: 2층 램프는 Neon 아님, PointLight 0.4 (빛 번짐 줄임). 벽은 차분한 베이지
  - 의자: MapBuilder chair() = Seat + [E] 앉기(SitPrompt, 서버에서 seat:Sit). 1층 대기 의자 4 + 2층 9
  - 손님: Config.AcuPatients (번호 101~, Config.patientData, fix = needle/cup/moxa, customersFor). 아픈 곳 찾기 없이 바로 시술, 도감 없음, 끝나면 걸어 나감
  - 미용침 src/client/fix/Needle.lua: 얼굴 경혈(Config.Acupoints) 꾹 → 깊이 게이지 초록에서 떼기. 다 놓으면 침은 돌지 않고 15초(STAY) 그대로 → 하나씩 뽑기
  - 부항 src/client/fix/Cup.lua: 손님 엎드림(data.prone). 등 자리 탭해서 붙이기(쪽) → 4.5초 기다림(어흐~) → 드래그로 훑으면 지나가는 컵마다 뽁, 이어서 떼면 음이 올라감(뾰보뵤보보복), 컵은 물리로 우수수 떨어지며 딸그락
  - 뜸 src/client/fix/Moxa.lua: 배 위 자리(Config.MoxaPoints) 탭해서 올리기 → 라이터 드래그로 불 붙이기(치익, 연기, 탁탁 소리) → 뜸마다 열기 막대, 초록(따끈)에서 탭 / 노랑 미지근 / 끝까지 두면 앗 뜨거
- 2층 체험(환자 플레이어): 빈 2층 침대에 [E] 누워 보기(LiePrompt, 손님 없고 아무도 없을 때) → 서버 demoLie 가 눕힘(부항은 엎드림, Config.lyingCFrame(L, prone)) + 그 침대 손님 멈춤(Timer 「체험 중」) → 클라 PatientMode onDemoBed 가 내 캐릭터로 같은 미니게임 실행(Config.demoData) → 끝나면 Remotes.DemoDone 으로 일어남
  - 의사가 있으면: 환자는 30초 대기(DemoBed doctorName) → 의사 [E] 플레이어 시술(StartDemoTreat) → 의사 화면은 X.run + ctx.relay, 서버 DemoFx 중계 → 환자 화면은 X.mirror(같은 Scene 으로 침/컵/뜸 재현) → DemoTreatDone → 환자 DemoHealed. 안 오거나 의사가 나가면 DemoSelf = 혼자 체험
  - Needle/Cup/Moxa 는 Scene(모양·소리) / run(입력) / mirror(알림 재생) 구조
  - 미용침 침대는 눕자마자 부위 선택(Notify DemoChoose → PatientMode showAreas → Remotes.DemoArea): 얼굴(바로 누움) / 목·등·허리(엎드림). Config.NeedleAreas, NEEDLE_CHOOSE_WAIT(20초 지나면 얼굴). 서버 demoChooseArea 가 다시 눕히고 Mattress 속성 NeedleArea → demoBegin. 의사는 그 부위 경혈로 시술(Config.demoData(tech, name, area))
  - 몸 뒤 경혈은 Config.Acupoints 에 part(Head/UpperTorso/LowerTorso) 붙은 것. Needle pointWorld 가 그 파트 뒷면에 놓음. 손님도 목/등/허리 침 손님 3명(acu_neck/back/waist, area)
- 누운 환자 플레이어 「어흐~」 버튼(PatientMode, 키 V): src/client/Voice.lua → Remotes.Voice → 다른 사람 화면엔 머리에서 3D 로 + 머리 위 글자. 서버는 침대에 누운 사람만, 0.7초 간격
- 소리 추가 `tools/render_extra.js`(node 만으로 합성): voice1~3(성대 펄스+포먼트로 만든 어흐), cupon, cupoff1~3, clink, flick, crackle → Config.Sounds

## 처음 온 사람 (2026-12-11 사용자 요청: 맵이 뭐 하는 건지 불친절, 바로 나가는 것 방지)
- 직업 선택 화면: 한 줄 소개 + 처음이면 카드마다 「첫 플레이 튜토리얼 · 🎓 XP +40」
- 튜토리얼 src/client/Tutorial.lua: 역할마다 한 번. 왼쪽 패널(지금 할 일 + 진행 바 + 보상) + 목표까지 빛 줄(Beam) + ▼ 거리 표시. 건너뛰기 가능(보상 없음)
  - 의사 5단계: 표지판 OPEN → 손님 [E] → 아픈 곳 찾기 → 교정 → 2층 계단
  - 환자 4단계: 2층 계단 → 빈 침대 누워 보기 → [어흐~] → 체험 끝
  - 단계는 check 함수 또는 Tutorial.mark(exam/fix/result/demo/voice/demoEnd) 로 넘어감 (Main.client, PatientMode 에서 부름)
  - 서버: data.tut { doctor/patient = "done"|"skip" }, player 속성 TutDoctor/TutPatient, Remotes.TutorialDone(role, skipped) → XP Config.TUTORIAL_XP(=인턴 승급). 역할 고르고 20초 안에 끝났다고 하면 무시
- 「어흐~」 버튼 쿨타임 Config.VOICE_COOLDOWN = 3초 (버튼 위에 남은 초)

## 한의원 운영 (TYCOON=true 일 때의 경제 포함, 2026-12)
- 의사: 배정된 한의원 지붕에 얼굴 프로필(BillboardGui, rbxthumb AvatarHeadShot). 문 옆 표지판 [F] OPEN/CLOSE (clinic 속성 Open)
- 손님: OPEN 이면 침대마다 1명씩(쌓이지 않음). 서버 Main 의 루프가 Mattress 속성 Customer/Treating 관리, 침대 위 Timer 빌보드에 「다음 손님까지 0m32s」/「⏳ 40s」. 40초(CUSTOMER_WAIT) 안에 진찰 안 하면 화나서 감. 간격 20~35초(LED -30%)
- 손님 NPC 는 각 클라이언트 src/client/Customers.lua 가 속성 보고 그림(문→침대 옆, 💢 나가기). 진찰하는 의사는 Customers.take 로 넘겨받음
- 계급(Config.Ranks, xp): 실습생 → 인턴 → 레지던트 → 전문의 → 명의. 기본 골절 교정 5가지(지압/침술/부항/추나요법/정골 교정)는 전부 실습생부터 가능
  - 상위 계급은 미용 시술(미용침, 미용뜸 등, Ranks[].unlock)용. 추나 침대가 아니라 업그레이드로 들이는 새 침대에서 함
  - 침술실(업그레이드 acu 💰2000): 한의원 왼쪽 칸 3번 침대(Config.ACU_BED, bedOffset), ServerStorage.ClinicExtras 의 AcuRoom. 미용침(Techniques.needle, rank 2 = 인턴부터) 손님만 옴 = Config.AcuPatients(손님 번호 101~, Config.patientData). 아픈 곳 찾기 없이 src/client/fix/Needle.lua: 얼굴 경혈(Config.Acupoints) 꾹 눌러 침 넣고 깊이 게이지 초록 칸에서 떼기. 도감 없음, 끝나면 걸어 나감
  - 미용뜸/미용 부항/미용 추나는 아직 이름만 (Ranks[].ready 없음 = 준비 중)
- 돈 💰/보석 💎/xp: Config.payFor. 실수 0이면 💎+1, 승급 💎+10. 가게 src/client/Shop.lua + 서버 Remotes.Shop
- 인테리어 가게(마을 왼쪽): 큰 공사 💰 LED 간판 / 침대 추가(2번 침대) / 2층 약국(진료비 +50%) — ServerStorage.ClinicExtras 에서 꺼내 붙임. 데코 💎 침대/약서랍장/칸막이/바닥 색·재질. Config.GemProducts 에 Developer Product id 넣으면 Robux 충전 버튼
- 보험사(마을 오른쪽, 환자): 보험 등급(Config.Insurance) 가입 → 치료 끝날 때마다 보험금. 의심도(+30/회, 초당 -0.5) 100 넘으면 지급 거절. 위험 첫 발견 💰+40

## 게임 안 말투 (사용자 요청 2026-12)
- AI가 쓴 것 같은 표현 금지. 시스템 문구(UI, 안내, 버튼)는 게임 UI처럼 짧은 명사형/라벨형: "직업 선택", "침대 옆에서 [E] · 다음 환자", "치료 끝"
- 청유형/말 거는 투 금지: "~할래요?", "~해 볼까요?", "~해 봐요", "~하세요", "~합니다" X. 대사(환자/NPC 말풍선)만 사람 말투
- 사실/숫자/의미는 그대로, 없는 내용 추가 금지. 문장 길이는 맥락 따라 들쭉날쭉해도 됨. 과장된 감성 표현, 미사여구 빼기

## 코드 구조
- `default.project.json` Rojo 프로젝트. `python3 tools/build_place.py` → `BoneASMR.rbxlx` (Rojo 없이 스튜디오에서 바로 열기용, src 수정 후 다시 빌드)
- `src/shared/Config.lua` 수치, 환자 데이터, 맵 배치
- `src/server/` 맵 생성(MapBuilder), 환자 R15 템플릿(PatientFactory), 기록 저장(Main)
- `src/client/` 도감(Collection), 효과음(Sfx), 게임 흐름(Main), UI(Hud), 타이틀(Title), 카메라(CamCtl), 환자 제어(PatientCtl), 아픈 곳 찾기(Search), 교정 방식(fix/)
- 문법은 Lua 5.1 호환으로만 작성 (타입 표기, +=, continue 안 씀) → luaparse 로 검사 가능

## 작업 규칙
- API 키/토큰은 코드나 커밋에 넣지 않고 환경변수로만 사용
- 한 번에 한 마일스톤씩: M1 맵+1인칭+환자1명 → M2 아픈 곳 찾기 → M3 교정 → M4 환자 5명 → M5 사운드/연출
