-- 게임 전체에서 쓰는 수치와 데이터 (서버/클라이언트 공용)
-- 조작 수치는 웹 프로토타입(docs/prototype/index.html)에서 그대로 가져옴

local Config = {}

----------------------------------------------------------------
-- 교정(Fix) 수치
----------------------------------------------------------------
Config.TH0 = 24 -- 시작 정렬 오차(도)
Config.TH0_RANDOM = 0.08 -- ±8% 랜덤
Config.CURED_AT = 0.6 -- 이 값 이하가 되면 완치
Config.TENSION_BASE = 0.42 -- 압력 증가: dt * (BASE + GROW * tension)
Config.TENSION_GROW = 0.28
Config.WEAK_MIN = 0.35 -- 이보다 약하면 변화 없음
Config.WIN0 = 0.68 -- 완벽 구간 시작
Config.WIN1 = 0.88 -- 완벽 구간 끝 (넘으면 과압)
Config.SOFT_FIX = 3.5 -- 약한 교정: -3.5도
Config.PERFECT_FIX = 8.5 -- 완벽 교정: -8.5도
Config.OVER_PENALTY = 3 -- 과압: +3도 (최대 TH0 * 1.2)

----------------------------------------------------------------
-- 아픈 곳 찾기 수치 (화면 픽셀 기준, 프로토타입은 960px 폭 기준)
----------------------------------------------------------------
Config.HIT_SLACK = 8 -- 정답 반경 + 8px 까지 정답
Config.HEAT_FALLOFF = 300 -- heat = clamp(1 - (거리 - 반경) / 300, 0, 1)
Config.REF_WIDTH = 960 -- 픽셀 수치를 화면 폭에 맞춰 늘리기 위한 기준 폭
Config.PAIN_RADIUS_STUDS = 0.55 -- 정답 반경(월드 기준)
Config.PAIN_RADIUS_MIN_PX = 26

----------------------------------------------------------------
-- 별점: 실수(과압 + 오답) 합계
----------------------------------------------------------------
function Config.starsFor(mistakes)
	if mistakes <= 2 then
		return 3
	elseif mistakes <= 6 then
		return 2
	end
	return 1
end

----------------------------------------------------------------
-- 환자 5명
-- joint: 아픈 곳 위치(Attachment)와 틀어지는 관절(Motor6D)
--        침대에 누우면 몸 왼쪽이 카메라를 향하므로 Left 관절을 씀
-- id:    도감 저장용 고유 이름 (바꾸면 저장된 수집 기록과 연결이 끊김)
-- bones: 이 환자에게서 나오는 뼈소리 종류 (Config.BoneKinds). 완벽한 교정 때 이 중 하나가 나고 도감에 수집됨
--        나중에 키캡 환자, 왁뿌볼 환자 등도 여기 한 칸 추가 + 새 소리 종류를 BoneKinds 에 추가하면 됨
-- fix:   교정 미니게임 (src/client/fix/): reflex 반사망치 바 / swing 망치 내려치기 / dial 목 돌리기 다이얼 /
--        hold 꾹 누르기 / beat 리듬 링. 판정·뼈소리·수집은 fix/Common.lua 공통
--        새 미니게임은 fix/ 에 모듈(title, hint, run(ctx)) 추가 → Main 의 FixMethods 에 등록
----------------------------------------------------------------
local function rgb(hex)
	return Color3.fromHex(hex)
end

Config.Patients = {
	{
		id = "hiker",
		bones = { "udu", "kkudeuk", "ppudeuk" },
		who = "등산 다녀온 아저씨",
		ko = "다리가 아파요… 무릎이 시큰거려요.",
		en = "My leg hurts.",
		part = "무릎 · Knee",
		done = "오오… 다리가 가벼워졌어요!",
		skin = rgb("#e9b999"),
		shirt = rgb("#4d7fb8"),
		pants = rgb("#3a4252"),
		hair = rgb("#2b2622"),
		joint = { part = "LeftLowerLeg", attachment = "LeftKneeRigAttachment", motor = "LeftKnee", axis = "X" },
		fix = "reflex",
	},
	{
		id = "office",
		bones = { "udeudeuk", "ugeujeok", "udeuk" },
		who = "야근하는 직장인",
		ko = "어깨가 안 올라가요…",
		en = "My shoulder is stuck.",
		part = "어깨 · Shoulder",
		done = "어깨가 날아갈 것 같아요!",
		skin = rgb("#efc7a6"),
		shirt = rgb("#8a5fb0"),
		pants = rgb("#2e3340"),
		hair = rgb("#1f1a17"),
		joint = {
			part = "LeftUpperArm",
			attachment = "LeftShoulderRigAttachment",
			motor = "LeftShoulder",
			axis = "Z",
		},
		fix = "swing",
	},
	{
		id = "student",
		bones = { "ttak", "udeuk", "udu" },
		who = "거북목 대학생",
		ko = "목이 뻣뻣해서 고개를 못 돌려요.",
		en = "My neck is stiff.",
		part = "목 · Neck",
		done = "와, 고개가 돌아가요!",
		skin = rgb("#f0cdb0"),
		shirt = rgb("#c9594f"),
		pants = rgb("#3d4a5c"),
		hair = rgb("#3a2a1c"),
		joint = { part = "Head", attachment = "NeckRigAttachment", motor = "Neck", axis = "Y" },
		fix = "dial",
	},
	{
		id = "mover",
		bones = { "ppudeuk", "kkudeuk", "ugeujeok" },
		who = "이사 도운 아주머니",
		ko = "허리가 끊어질 것 같아요.",
		en = "My lower back is killing me.",
		part = "허리 · Lower back",
		done = "아이고 시원해라, 십 년은 젊어졌네!",
		skin = rgb("#e6b490"),
		shirt = rgb("#4aa08a"),
		pants = rgb("#5a4a6a"),
		hair = rgb("#4a3a32"),
		joint = { part = "UpperTorso", attachment = "WaistRigAttachment", motor = "Waist", axis = "Z" },
		fix = "hold",
	},
	{
		id = "soccer",
		bones = { "ttuk", "ttak", "udeudeuk" },
		who = "축구하다 삐끗한 청년",
		ko = "발목이 시큰거려요.",
		en = "My ankle hurts.",
		part = "발목 · Ankle",
		done = "다시 뛸 수 있겠어요!",
		skin = rgb("#d9a07a"),
		shirt = rgb("#e0a82e"),
		pants = rgb("#2f4f7a"),
		hair = rgb("#17130f"),
		joint = { part = "LeftFoot", attachment = "LeftAnkleRigAttachment", motor = "LeftAnkle", axis = "Z" },
		fix = "beat",
	},
}

----------------------------------------------------------------
-- 효과음 (웹 프로토타입의 Web Audio 소리를 그대로 녹음해서 업로드한 것)
-- 원본 파일: assets/sfx/*.wav
----------------------------------------------------------------
Config.Sounds = {
	crack = {
		"rbxassetid://102612082737028",
		"rbxassetid://113107483088293",
		"rbxassetid://101899988107492",
		"rbxassetid://88437508962964",
	},
	snap = "rbxassetid://72870938429697",
	pop = { "rbxassetid://122196859773249", "rbxassetid://75610745376621" },
	tap = "rbxassetid://89354997389061",
	hurt = "rbxassetid://70932723479688",
	chime = "rbxassetid://126009119774046",
	creak = "rbxassetid://72195084473760",
	ambient = "rbxassetid://99961399508804",
}

----------------------------------------------------------------
-- 뼈소리 라이브러리 (tools/render_bones.js 로 합성 → assets/bones/*.wav)
-- 종류마다 변형 3개. 환자를 치료하면서 나온 소리를 도감에 수집함
----------------------------------------------------------------
Config.BoneKinds = {
	{ kind = "ttuk", name = "뚝" },
	{ kind = "ttak", name = "딱" },
	{ kind = "udu", name = "우두둑" },
	{ kind = "udeuk", name = "우드득" },
	{ kind = "udeudeuk", name = "우드드덕" },
	{ kind = "ugeujeok", name = "우그적" },
	{ kind = "ppudeuk", name = "뿌드득" },
	{ kind = "kkudeuk", name = "꾸드득" },
}
Config.BoneKindName = {}
for _, k in ipairs(Config.BoneKinds) do
	Config.BoneKindName[k.kind] = k.name
end

Config.BoneSounds = {
	{ key = "ttuk1", kind = "ttuk", id = "rbxassetid://113803759300198" },
	{ key = "ttuk2", kind = "ttuk", id = "rbxassetid://122230333925604" },
	{ key = "ttuk3", kind = "ttuk", id = "rbxassetid://100377263714229" },
	{ key = "ttak1", kind = "ttak", id = "rbxassetid://124804302007799" },
	{ key = "ttak2", kind = "ttak", id = "rbxassetid://114563388205343" },
	{ key = "ttak3", kind = "ttak", id = "rbxassetid://113576685605233" },
	{ key = "udu1", kind = "udu", id = "rbxassetid://130208824770529" },
	{ key = "udu2", kind = "udu", id = "rbxassetid://84791163685685" },
	{ key = "udu3", kind = "udu", id = "rbxassetid://101675249198171" },
	{ key = "udeuk1", kind = "udeuk", id = "rbxassetid://76250564281112" },
	{ key = "udeuk2", kind = "udeuk", id = "rbxassetid://138403929968635" },
	{ key = "udeuk3", kind = "udeuk", id = "rbxassetid://126381277338614" },
	{ key = "udeudeuk1", kind = "udeudeuk", id = "rbxassetid://79758184666456" },
	{ key = "udeudeuk2", kind = "udeudeuk", id = "rbxassetid://74534172305094" },
	{ key = "udeudeuk3", kind = "udeudeuk", id = "rbxassetid://89956158169688" },
	{ key = "ugeujeok1", kind = "ugeujeok", id = "rbxassetid://84679023037411" },
	{ key = "ugeujeok2", kind = "ugeujeok", id = "rbxassetid://118350784753586" },
	{ key = "ugeujeok3", kind = "ugeujeok", id = "rbxassetid://119854425648820" },
	{ key = "ppudeuk1", kind = "ppudeuk", id = "rbxassetid://103778480761249" },
	{ key = "ppudeuk2", kind = "ppudeuk", id = "rbxassetid://85234098610543" },
	{ key = "ppudeuk3", kind = "ppudeuk", id = "rbxassetid://126226824427247" },
	{ key = "kkudeuk1", kind = "kkudeuk", id = "rbxassetid://137398553968991" },
	{ key = "kkudeuk2", kind = "kkudeuk", id = "rbxassetid://83549904238068" },
	{ key = "kkudeuk3", kind = "kkudeuk", id = "rbxassetid://140254018459529" },
}
Config.BoneSoundByKey = {}
for _, s in ipairs(Config.BoneSounds) do
	Config.BoneSoundByKey[s.key] = s
end

-- 이 환자에게서 나올 수 있는 뼈소리 목록 (patient.bones 의 종류들)
function Config.soundsForPatient(p)
	local list = {}
	for _, s in ipairs(Config.BoneSounds) do
		for _, kind in ipairs(p.bones) do
			if s.kind == kind then
				table.insert(list, s)
			end
		end
	end
	return list
end

Config.PatientById = {}
for i, p in ipairs(Config.Patients) do
	p.index = i
	Config.PatientById[p.id] = p
end

----------------------------------------------------------------
-- 맵 배치 (서버 MapBuilder와 클라이언트가 같이 씀)
----------------------------------------------------------------
local FLOOR = 0.2
Config.Layout = {
	floorY = FLOOR,
	-- 침대: x 방향으로 길게, 머리는 +x 쪽
	bedCenter = Vector3.new(16, FLOOR, -25),
	bedSize = Vector3.new(10, 2.8, 4.2),
	-- 의사(플레이어)가 서는 자리 (진찰 카메라 뒤쪽이라 화면에 안 걸림)
	doctorSpot = CFrame.lookAt(Vector3.new(16, FLOOR + 3, -15), Vector3.new(16, FLOOR + 3, -25)),
	-- 줄 선 환자 위치 (1번이 맨 앞). 모두 침대 쪽(-z)을 봄
	queue = {
		Vector3.new(9, FLOOR, -15),
		Vector3.new(9, FLOOR, -11.5),
		Vector3.new(9, FLOOR, -8),
		Vector3.new(9, FLOOR, -4.5),
		Vector3.new(9, FLOOR, -1),
	},
	-- 진찰 카메라 (침대 위에서 내려다봄)
	examCameraPos = Vector3.new(16.5, FLOOR + 12.5, -16.5),
	examCameraFocus = Vector3.new(16.5, FLOOR + 3, -25),
	-- 타이틀 화면에서 보여줄 건물 정면
	titleCameraPos = Vector3.new(-14, 9, 42),
	titleCameraFocus = Vector3.new(0, 10, 8),
	spawn = Vector3.new(0, FLOOR, 32),
}

return Config
