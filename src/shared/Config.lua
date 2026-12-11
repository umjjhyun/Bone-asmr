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
	-- tools/render_extra.js
	voice = { "rbxassetid://117668905948827", "rbxassetid://94139960921997", "rbxassetid://87623253339771" }, -- 어흐~
	cupon = "rbxassetid://124067400680769",
	cupoff = { "rbxassetid://116212325306364", "rbxassetid://106530022476656", "rbxassetid://125627608531114" },
	clink = "rbxassetid://129849985846099",
	flick = "rbxassetid://93318058061270",
	crackle = "rbxassetid://115120334225474",
}

-- 타이쿤(돈/업그레이드/보험/가게). false = 체험 위주: 돈 없음, 침대 2개 + 2층 시술실 기본
Config.TYCOON = false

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

----------------------------------------------------------------
-- 미용침 손님 (침술실 전용, 손님 번호 = 100 + n)
-- 경혈 위치: 얼굴 기준 x(좌우 -1~1), y(아래 -1 ~ 위 1). depth = 초록 칸 (0~1)
----------------------------------------------------------------
Config.ACU_BASE = 100
Config.Acupoints = {
	indang = { name = "인당", x = 0, y = 0.28, depth = { 0.25, 0.45 } },
	yangbaekL = { name = "양백", x = -0.38, y = 0.55, depth = { 0.22, 0.4 } },
	yangbaekR = { name = "양백", x = 0.38, y = 0.55, depth = { 0.22, 0.4 } },
	chanjukL = { name = "찬죽", x = -0.2, y = 0.32, depth = { 0.25, 0.42 } },
	chanjukR = { name = "찬죽", x = 0.2, y = 0.32, depth = { 0.25, 0.42 } },
	taeyangL = { name = "태양", x = -0.82, y = 0.28, depth = { 0.35, 0.55 } },
	taeyangR = { name = "태양", x = 0.82, y = 0.28, depth = { 0.35, 0.55 } },
	sabaekL = { name = "사백", x = -0.34, y = -0.05, depth = { 0.3, 0.48 } },
	sabaekR = { name = "사백", x = 0.34, y = -0.05, depth = { 0.3, 0.48 } },
	younghyangL = { name = "영향", x = -0.26, y = -0.28, depth = { 0.4, 0.6 } },
	younghyangR = { name = "영향", x = 0.26, y = -0.28, depth = { 0.4, 0.6 } },
	jichangL = { name = "지창", x = -0.32, y = -0.52, depth = { 0.45, 0.65 } },
	jichangR = { name = "지창", x = 0.32, y = -0.52, depth = { 0.45, 0.65 } },
	hyeopgeoL = { name = "협거", x = -0.72, y = -0.55, depth = { 0.55, 0.75 } },
	hyeopgeoR = { name = "협거", x = 0.72, y = -0.55, depth = { 0.55, 0.75 } },
	seungjang = { name = "승장", x = 0, y = -0.78, depth = { 0.45, 0.62 } },

	-- 몸 뒤쪽 (엎드려 누움). part = 붙는 몸 파트, 뒷면 기준 x 좌우, y 위아래
	pungjiL = { name = "풍지", part = "Head", x = -0.42, y = -0.42, depth = { 0.3, 0.5 } },
	pungjiR = { name = "풍지", part = "Head", x = 0.42, y = -0.42, depth = { 0.3, 0.5 } },
	pungbu = { name = "풍부", part = "Head", x = 0, y = -0.55, depth = { 0.35, 0.52 } },
	cheonjuL = { name = "천주", part = "Head", x = -0.22, y = -0.8, depth = { 0.35, 0.55 } },
	cheonjuR = { name = "천주", part = "Head", x = 0.22, y = -0.8, depth = { 0.35, 0.55 } },
	daechu = { name = "대추", part = "UpperTorso", x = 0, y = 0.9, depth = { 0.4, 0.6 } },
	gyeonjeongL = { name = "견정", part = "UpperTorso", x = -0.7, y = 0.88, depth = { 0.45, 0.65 } },
	gyeonjeongR = { name = "견정", part = "UpperTorso", x = 0.7, y = 0.88, depth = { 0.45, 0.65 } },
	pyesuL = { name = "폐수", part = "UpperTorso", x = -0.32, y = 0.5, depth = { 0.4, 0.6 } },
	pyesuR = { name = "폐수", part = "UpperTorso", x = 0.32, y = 0.5, depth = { 0.4, 0.6 } },
	gohwangL = { name = "고황", part = "UpperTorso", x = -0.66, y = 0.35, depth = { 0.45, 0.65 } },
	gohwangR = { name = "고황", part = "UpperTorso", x = 0.66, y = 0.35, depth = { 0.45, 0.65 } },
	simsuL = { name = "심수", part = "UpperTorso", x = -0.32, y = 0.1, depth = { 0.4, 0.62 } },
	simsuR = { name = "심수", part = "UpperTorso", x = 0.32, y = 0.1, depth = { 0.4, 0.62 } },
	gyeoksuL = { name = "격수", part = "UpperTorso", x = -0.32, y = -0.3, depth = { 0.45, 0.65 } },
	gyeoksuR = { name = "격수", part = "UpperTorso", x = 0.32, y = -0.3, depth = { 0.45, 0.65 } },
	sinsuL = { name = "신수", part = "UpperTorso", x = -0.32, y = -0.8, depth = { 0.5, 0.7 } },
	sinsuR = { name = "신수", part = "UpperTorso", x = 0.32, y = -0.8, depth = { 0.5, 0.7 } },
	jisilL = { name = "지실", part = "UpperTorso", x = -0.7, y = -0.8, depth = { 0.5, 0.72 } },
	jisilR = { name = "지실", part = "UpperTorso", x = 0.7, y = -0.8, depth = { 0.5, 0.72 } },
	yoyang = { name = "요양관", part = "LowerTorso", x = 0, y = 0.2, depth = { 0.5, 0.7 } },
	daejangL = { name = "대장수", part = "LowerTorso", x = -0.36, y = 0, depth = { 0.55, 0.75 } },
	daejangR = { name = "대장수", part = "LowerTorso", x = 0.36, y = 0, depth = { 0.55, 0.75 } },
}

-- 침 맞는 부위 (2층 미용침 침대에서 환자 플레이어가 고름). prone = 엎드림, cam = 카메라 거리
Config.NEEDLE_AREAS = { "face", "neck", "back", "waist" }
Config.NeedleAreas = {
	face = { name = "얼굴", icon = "🙂", prone = false, cam = 4.6 },
	neck = { name = "목", icon = "🦒", prone = true, cam = 4.4 },
	back = { name = "등", icon = "🔙", prone = true, cam = 5.6 },
	waist = { name = "허리", icon = "🧍", prone = true, cam = 5.4 },
}

local HEAD_JOINT = { part = "Head", attachment = "NeckRigAttachment", motor = "Neck", axis = "Y" }
Config.AcuPatients = {
	{
		id = "acu_forehead",
		who = "거울 자주 보는 아주머니",
		ko = "이마 주름이 자꾸 신경 쓰여요.",
		en = "My forehead wrinkles bother me.",
		part = "이마 · Forehead",
		done = "어머, 이마가 맨질맨질해요!",
		skin = rgb("#f0c8a8"),
		shirt = rgb("#c86a8a"),
		pants = rgb("#4a3e52"),
		hair = rgb("#5a3424"),
		points = { "indang", "yangbaekL", "yangbaekR", "chanjukL", "chanjukR" },
	},
	{
		id = "acu_puffy",
		who = "아침마다 붓는 회사원",
		ko = "아침마다 얼굴이 퉁퉁 부어요.",
		en = "My face gets puffy every morning.",
		part = "볼 · Cheeks",
		done = "얼굴이 한결 가벼워요!",
		skin = rgb("#e8b896"),
		shirt = rgb("#7d8fa8"),
		pants = rgb("#2f3440"),
		hair = rgb("#1e1a18"),
		points = { "sabaekL", "sabaekR", "younghyangL", "younghyangR", "jichangL", "jichangR" },
	},
	{
		id = "acu_darkcircle",
		who = "밤샘 게이머",
		ko = "다크서클이 턱까지 내려왔어요.",
		en = "My dark circles reach my chin.",
		part = "눈가 · Eyes",
		done = "눈이 번쩍 떠져요!",
		skin = rgb("#dcb08e"),
		shirt = rgb("#3c3c48"),
		pants = rgb("#262a30"),
		hair = rgb("#2a2a34"),
		points = { "chanjukL", "chanjukR", "taeyangL", "taeyangR", "sabaekL", "sabaekR" },
	},
	{
		id = "acu_jaw",
		who = "결혼식 앞둔 신랑",
		ko = "사진 찍기 전에 턱선 좀 살려 주세요.",
		en = "Sharpen my jawline before the photos.",
		part = "턱선 · Jawline",
		done = "사진 잘 나오겠는데요?",
		skin = rgb("#e4b48e"),
		shirt = rgb("#f4f4f0"),
		pants = rgb("#22242c"),
		hair = rgb("#191512"),
		points = { "hyeopgeoL", "hyeopgeoR", "jichangL", "jichangR", "seungjang" },
	},
	{
		id = "acu_idol",
		who = "오디션 앞둔 연습생",
		ko = "내일 오디션이에요. 얼굴 좀 살려 주세요!",
		en = "Audition tomorrow. Save my face!",
		part = "얼굴 전체 · Face",
		done = "이 얼굴이면 붙겠어요!",
		skin = rgb("#f4d2b8"),
		shirt = rgb("#ffb0c8"),
		pants = rgb("#5c6cb0"),
		hair = rgb("#e8d070"),
		points = { "indang", "taeyangL", "taeyangR", "younghyangL", "younghyangR", "hyeopgeoL", "hyeopgeoR" },
	},
	{
		id = "acu_neck",
		area = "neck",
		who = "모니터만 보는 개발자",
		ko = "목이 앞으로 쭉 빠졌어요.",
		en = "My neck sticks forward.",
		part = "목 · Neck",
		done = "목이 쑥 들어간 느낌이에요!",
		skin = rgb("#e6b892"),
		shirt = rgb("#3a4a5a"),
		pants = rgb("#2a2c30"),
		hair = rgb("#24201c"),
		points = { "pungjiL", "pungjiR", "cheonjuL", "cheonjuR", "daechu", "gyeonjeongL", "gyeonjeongR" },
	},
	{
		id = "acu_back",
		area = "back",
		who = "배낭 메고 출근하는 대학원생",
		ko = "날개뼈 사이가 콕콕 쑤셔요.",
		en = "It stings between my shoulder blades.",
		part = "등 · Back",
		done = "등에 날개 단 것 같아요!",
		skin = rgb("#f0c6a2"),
		shirt = rgb("#6a8a5a"),
		pants = rgb("#34383e"),
		hair = rgb("#1a1612"),
		points = { "pyesuL", "pyesuR", "gohwangL", "gohwangR", "simsuL", "simsuR", "gyeoksuL", "gyeoksuR" },
	},
	{
		id = "acu_waist",
		area = "waist",
		who = "장거리 운전한 기사님",
		ko = "허리가 뻐근해서 못 앉겠어요.",
		en = "My lower back is too stiff to sit.",
		part = "허리 · Lower back",
		done = "허리가 쫙 펴지네요!",
		skin = rgb("#d4a07a"),
		shirt = rgb("#c8a040"),
		pants = rgb("#2e2e34"),
		hair = rgb("#3a3a3a"),
		points = { "sinsuL", "sinsuR", "jisilL", "jisilR", "yoyang", "daejangL", "daejangR" },
	},
}
-- 부항 손님 (엎드려 누움, 등에 컵) / 뜸 손님 (배에 뜸)
local BACK_JOINT = { part = "UpperTorso", attachment = "WaistRigAttachment", motor = "Waist", axis = "Z" }
local more = {
	{
		fix = "cup",
		id = "cup_courier",
		who = "택배 기사",
		ko = "등이 돌덩이 같아요.",
		en = "My back feels like a rock.",
		part = "등 · Back",
		done = "어흐~ 등이 풀렸어요!",
		skin = rgb("#d9a47e"),
		shirt = rgb("#8a5a3a"),
		pants = rgb("#3a3a40"),
		hair = rgb("#1c1814"),
		cups = 6,
	},
	{
		fix = "cup",
		id = "cup_gym",
		who = "등 운동 다음 날 헬스인",
		ko = "어제 등 운동 했다가 몸이 안 움직여요.",
		en = "Back day yesterday. Can't move.",
		part = "등 · Back",
		done = "이제 또 운동하러 갈 수 있겠어요!",
		skin = rgb("#c88e66"),
		shirt = rgb("#d23c3c"),
		pants = rgb("#20242c"),
		hair = rgb("#2a1e16"),
		cups = 8,
	},
	{
		fix = "cup",
		id = "cup_student",
		who = "시험 끝난 수험생",
		ko = "책상에만 있었더니 등이 굳었어요.",
		en = "Too much studying. My back is stiff.",
		part = "등 · Back",
		done = "등이 가벼워요. 놀러 가야지!",
		skin = rgb("#f0c8a4"),
		shirt = rgb("#4c6ea8"),
		pants = rgb("#2c3442"),
		hair = rgb("#141210"),
		cups = 8,
	},
	{
		fix = "moxa",
		id = "moxa_grandma",
		who = "배가 찬 할머니",
		ko = "배가 늘 차가워.",
		en = "My belly is always cold.",
		part = "배 · Belly",
		done = "아이고, 뜨끈하니 좋다~",
		skin = rgb("#e4b896"),
		shirt = rgb("#9a6aa8"),
		pants = rgb("#4a3a32"),
		hair = rgb("#d8d4d0"),
		moxa = { "jungwan", "cheonchuL", "cheonchuR", "gwanwon" },
	},
	{
		fix = "moxa",
		id = "moxa_office",
		who = "에어컨 바로 밑자리 회사원",
		ko = "에어컨 바람 때문에 배가 싸해요.",
		en = "The AC is right above my desk.",
		part = "배 · Belly",
		done = "속이 따뜻해졌어요!",
		skin = rgb("#eabc98"),
		shirt = rgb("#e8e8e4"),
		pants = rgb("#33363c"),
		hair = rgb("#3a2618"),
		moxa = { "jungwan", "cheonchuL", "cheonchuR" },
	},
	{
		fix = "moxa",
		id = "moxa_fisher",
		who = "얼음낚시 다녀온 아저씨",
		ko = "얼음낚시 하다가 몸이 꽁꽁 얼었어요.",
		en = "Ice fishing froze me solid.",
		part = "배 · Belly",
		done = "몸이 사르르 녹네요~",
		skin = rgb("#d6a07c"),
		shirt = rgb("#3e6a4a"),
		pants = rgb("#3a3428"),
		hair = rgb("#262220"),
		moxa = { "jungwan", "cheonchuL", "cheonchuR", "gwanwon", "sangwan" },
	},
}
for _, p in ipairs(more) do
	table.insert(Config.AcuPatients, p)
end
for k, p in ipairs(Config.AcuPatients) do
	p.index = Config.ACU_BASE + k
	p.fix = p.fix or "needle"
	p.beauty = true
	if p.fix == "needle" then
		p.area = p.area or "face"
	end
	p.prone = p.fix == "cup" or (p.area ~= nil and Config.NeedleAreas[p.area].prone)
	p.joint = p.area == "face" and HEAD_JOINT or BACK_JOINT
	p.bones = {}
end

-- 뜸 자리 (몸통 앞면 기준 x 좌우, y 위아래)
Config.MoxaPoints = {
	sangwan = { name = "상완", x = 0, y = 0.15 },
	jungwan = { name = "중완", x = 0, y = -0.25 },
	cheonchuL = { name = "천추", x = -0.48, y = -0.62 },
	cheonchuR = { name = "천추", x = 0.48, y = -0.62 },
	gwanwon = { name = "관원", x = 0, y = -1.05 },
}

-- 환자 플레이어가 2층 침대에 누워 직접 체험할 때 쓰는 시술 데이터
-- (그 시술 손님 중 가장 큰 것. 침은 고른 부위 area 의 손님 중에서)
function Config.demoData(tech, name, area)
	local list = Config.customersFor(tech)
	local base = Config.patientData(list[#list])
	if tech == "needle" then
		area = Config.NeedleAreas[area or ""] and area or "face"
		base = nil
		for _, idx in ipairs(list) do
			local p = Config.patientData(idx)
			if p.area == area and (not base or #p.points >= #base.points) then
				base = p
			end
		end
	end
	if not base then
		return nil
	end
	local d = {}
	for k, v in pairs(base) do
		d[k] = v
	end
	d.who = name or "나"
	d.ko = "한번 받아 볼게요."
	d.en = "Let me try it."
	d.done = "어흐~ 좋다!"
	d.demo = true
	return d
end

-- 시술 침대에 맞는 손님 번호들
function Config.customersFor(tech)
	local list = {}
	for _, p in ipairs(Config.AcuPatients) do
		if p.fix == tech then
			table.insert(list, p.index)
		end
	end
	return list
end

-- 손님 번호 → 데이터 (1~5 골절 손님, 101~ 미용침 손님)
function Config.patientData(index)
	if type(index) ~= "number" then
		return nil
	end
	if index > Config.ACU_BASE then
		return Config.AcuPatients[index - Config.ACU_BASE]
	end
	return Config.Patients[index]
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

----------------------------------------------------------------
-- 멀티플레이: 한의원 3곳 (의사 1명당 1곳), 나머지는 환자
----------------------------------------------------------------
Config.MAX_DOCTORS = 3
Config.CLINIC_COUNT = 3
Config.TownSpawn = Vector3.new(0, 3, 88) -- 환자가 시작하는 곳 (공원)
Config.TUTORIAL_XP = 40 -- 튜토리얼 끝 보상 (역할마다 한 번)
Config.VOICE_COOLDOWN = 3 -- 「어흐~」 버튼 쿨타임 (초)
Config.NEEDLE_CHOOSE_WAIT = 20 -- 미용침 침대에서 부위 고르는 시간 (지나면 얼굴)
Config.SELF_TREAT_WAIT = 30 -- 의사가 이 시간 안에 진료를 안 시작하면 원장님(NPC) 안내로 직접 치료

-- i 번 한의원의 위치 (2번이 가운데, 원래 좌표)
function Config.clinicOffset(i)
	return Vector3.new((i - 2) * 90, 0, 0)
end

-- i 번 한의원 기준으로 옮긴 배치표
function Config.clinicLayout(i)
	local o = Config.clinicOffset(i)
	local b = Config.Layout
	local q = {}
	for k, v in ipairs(b.queue) do
		q[k] = v + o
	end
	return {
		index = i,
		floorY = b.floorY,
		bedCenter = b.bedCenter + o,
		bedSize = b.bedSize,
		doctorSpot = b.doctorSpot + o,
		queue = q,
		examCameraPos = b.examCameraPos + o,
		examCameraFocus = b.examCameraFocus + o,
		titleCameraPos = b.titleCameraPos,
		titleCameraFocus = b.titleCameraFocus,
		spawn = b.spawn + o,
	}
end

-- 침대에 누운 자세 (HumanoidRootPart 기준). 얼굴은 위, 머리는 베개(+x) 쪽
function Config.lyingCFrame(layout, prone)
	local c = layout.bedCenter
	local pos = Vector3.new(c.X + 0.4, c.Y + layout.bedSize.Y + 0.55, c.Z)
	if prone then
		-- 엎드림 (등이 위)
		return CFrame.lookAt(pos, pos - Vector3.new(0, 1, 0), Vector3.new(1, 0, 0))
	end
	return CFrame.lookAt(pos, pos + Vector3.new(0, 1, 0), Vector3.new(1, 0, 0))
end

-- 플레이어 아바타가 다쳤을 때 꺾이는 모양: bend(도)를 theta/TH0 비율만큼
function Config.injuryBend(joint, theta)
	local k = math.clamp(theta / Config.TH0, 0, 1.3)
	local r = math.rad((joint.bend or 40) * k)
	local axis = joint.bendAxis or joint.axis
	if axis == "X" then
		return CFrame.Angles(r, 0, 0)
	elseif axis == "Y" then
		return CFrame.Angles(0, r, 0)
	end
	return CFrame.Angles(0, 0, r)
end

-- 관절 틀어짐 회전 (서버/클라이언트가 같은 모양을 쓰도록)
function Config.twist(axis, deg)
	local r = math.rad(deg * 1.6)
	if axis == "X" then
		return CFrame.Angles(r, 0, 0)
	elseif axis == "Y" then
		return CFrame.Angles(0, r, 0)
	end
	return CFrame.Angles(0, 0, r)
end

----------------------------------------------------------------
-- 관절(부위)별 정보: 아픈 곳, 틀어지는 관절, 교정 미니게임
----------------------------------------------------------------
Config.Joints = {
	knee = {
		bendAxis = "Z",
		bend = 70,
		name = "무릎 · Knee",
		part = "LeftLowerLeg",
		attachment = "LeftKneeRigAttachment",
		motor = "LeftKnee",
		axis = "X",
		fix = "reflex",
	},
	shoulder = {
		bendAxis = "Z",
		bend = -65,
		name = "어깨 · Shoulder",
		part = "LeftUpperArm",
		attachment = "LeftShoulderRigAttachment",
		motor = "LeftShoulder",
		axis = "Z",
		fix = "swing",
	},
	neck = {
		bendAxis = "Z",
		bend = 55,
		name = "목 · Neck",
		part = "Head",
		attachment = "NeckRigAttachment",
		motor = "Neck",
		axis = "Y",
		fix = "dial",
	},
	back = {
		bendAxis = "Z",
		bend = 35,
		name = "허리 · Lower back",
		part = "UpperTorso",
		attachment = "WaistRigAttachment",
		motor = "Waist",
		axis = "Z",
		fix = "hold",
	},
	ankle = {
		bendAxis = "Z",
		bend = 60,
		name = "발목 · Ankle",
		part = "LeftFoot",
		attachment = "LeftAnkleRigAttachment",
		motor = "LeftAnkle",
		axis = "Z",
		fix = "beat",
	},
}

----------------------------------------------------------------
-- 마을에 숨은 위험 8가지 (환자 전용). 닿으면 다치고 뼈가 뒤틀림 → 한의원에서 치료
-- 서버 Hazards.lua 가 실제 물체와 판정을 만듦. pos 는 대략적인 위치
----------------------------------------------------------------
Config.Hazards = {
	{
		id = "bike",
		icon = "🚲",
		name = "자전거 탄 행인",
		how = "인도로 달려온 자전거랑 쾅 부딪혔다",
		joint = "knee",
		bones = { "udu", "kkudeuk", "ttuk" },
		ko = "자전거에 치여서 무릎이 시큰거려요…",
		en = "A bike crashed into my knee.",
	},
	{
		id = "curb",
		icon = "🧱",
		name = "튀어나온 보도블럭",
		how = "살짝 튀어나온 보도블럭에 걸려 발목을 삐끗!",
		joint = "ankle",
		bones = { "ttak", "udeuk", "udeudeuk" },
		ko = "보도블럭에 걸려서 발목을 삐었어요.",
		en = "I tripped on a curb and twisted my ankle.",
	},
	{
		id = "banana",
		icon = "🍌",
		name = "바나나 껍질",
		how = "공원 길에 떨어진 바나나 껍질에 미끄러져 엉덩방아!",
		joint = "back",
		bones = { "ppudeuk", "ugeujeok", "kkudeuk" },
		ko = "바나나 껍질 밟고 넘어져서 허리가…",
		en = "I slipped on a banana peel. My back!",
	},
	{
		id = "manhole",
		icon = "🕳",
		name = "열린 맨홀",
		how = "뚜껑이 열린 맨홀에 한쪽 다리가 쑥!",
		joint = "knee",
		bones = { "kkudeuk", "udu", "ppudeuk" },
		ko = "맨홀에 빠져서 무릎을 찧었어요.",
		en = "I fell into a manhole and banged my knee.",
	},
	{
		id = "sign",
		icon = "🪧",
		name = "낮게 걸린 간판",
		how = "골목에 낮게 걸린 간판에 머리를 꽝!",
		joint = "neck",
		bones = { "ttak", "udu", "udeuk" },
		ko = "간판에 머리 박아서 목이 안 돌아가요.",
		en = "I hit my head on a sign. My neck is stuck.",
	},
	{
		id = "ice",
		icon = "🧊",
		name = "빙판길",
		how = "그늘진 빙판에서 미끄러져 어깨부터 떨어졌다",
		joint = "shoulder",
		bones = { "udeudeuk", "ugeujeok", "ttuk" },
		ko = "빙판에 미끄러져서 어깨가 안 올라가요.",
		en = "I slipped on ice and landed on my shoulder.",
	},
	{
		id = "ball",
		icon = "⚽",
		name = "날아온 축구공",
		how = "공원에서 날아온 축구공에 맞고 목이 홱 돌아갔다",
		joint = "neck",
		bones = { "ttuk", "ttak", "udeuk" },
		ko = "축구공에 맞아서 목이 뻣뻣해요.",
		en = "A soccer ball hit me. My neck is stiff.",
	},
	{
		id = "box",
		icon = "📦",
		name = "무거운 택배 상자",
		how = "엄청 무거운 택배 상자를 번쩍 들다가 허리를 삐끗했다",
		joint = "back",
		bones = { "ppudeuk", "ugeujeok", "udeudeuk" },
		ko = "택배 상자 들다가 허리를 삐끗했어요.",
		en = "I hurt my back lifting a heavy box.",
	},
}
----------------------------------------------------------------
-- 한의원 운영: 문 OPEN 이면 손님이 한 명씩 옴 (침대마다 1명)
----------------------------------------------------------------
Config.CUSTOMER_WAIT = 40 -- 침대 앞에 선 뒤 이 시간 안에 진찰 안 하면 화나서 감
Config.CUSTOMER_WALK = 4 -- 문에서 침대까지 걸어오는 시간
Config.CUSTOMER_GAP_MIN = 20 -- 다음 손님까지 (초, 랜덤)
Config.CUSTOMER_GAP_MAX = 35
Config.CUSTOMER_FIRST = 5 -- 문 연 직후 첫 손님

-- 1·2: 1층 골절 교정 / 3·4·5: 2층 시술실 (미용침 · 부항 · 뜸)
Config.BED_COUNT = 5
Config.ACU_BED = 3
Config.BedTech = { [3] = "needle", [4] = "cup", [5] = "moxa" }
Config.FLOOR2 = 17.1 -- 2층 바닥 높이 (지붕 위)

function Config.isUpstairs(b)
	return Config.BedTech[b] ~= nil
end

-- 침대 b 번이 1번 침대에서 얼마나 떨어졌나 (2번은 +z 12, 2층은 x 로 나란히)
function Config.bedOffset(b)
	if Config.BedTech[b] then
		local dy = Config.FLOOR2 - Config.Layout.floorY
		return Vector3.new(-28 + (b - 3) * 16, dy, -5)
	end
	return Vector3.new(0, 0, ((b or 1) - 1) * 12)
end

-- 2층 가는 길 (한의원 기준): 정문 → 왼쪽 실내 계단 (앞에서 뒤로 올라감) → 2층 침대 쪽
function Config.upstairsPath(clinicIndex)
	local o = Config.clinicOffset(clinicIndex)
	local f1 = Config.Layout.floorY
	local f2 = Config.FLOOR2
	return {
		o + Vector3.new(0, 0, 16),
		o + Vector3.new(0, f1, 5),
		o + Vector3.new(-8, f1, -3),
		o + Vector3.new(-28, f1, -2.4),
		o + Vector3.new(-28, f2, -28),
		o + Vector3.new(-28, f2, -31.5),
		o + Vector3.new(-22, f2, -24),
	}
end

-- 침대 b 번 배치
function Config.bedLayout(clinicIndex, b)
	local L = Config.clinicLayout(clinicIndex)
	local d = Config.bedOffset(b)
	L.bed = b
	L.bedCenter = L.bedCenter + d
	L.doctorSpot = L.doctorSpot + d
	L.examCameraPos = L.examCameraPos + d
	L.examCameraFocus = L.examCameraFocus + d
	-- 손님이 서는 곳: 침대 발치(-x) 옆, 침대를 봄
	L.standSpot = L.bedCenter + Vector3.new(-7.5, 0, 3.2)
	L.door = Config.clinicOffset(clinicIndex) + Vector3.new(0, L.floorY, 8)
	-- 손님이 문에서 침대까지 걷는 길 (마지막은 standSpot)
	if Config.isUpstairs(b) then
		L.upstairs = true
		L.entry = Config.upstairsPath(clinicIndex)
	else
		L.entry = { Vector3.new(L.door.X, L.door.Y, L.door.Z + 4), Vector3.new(L.door.X, L.door.Y, L.door.Z - 4) }
	end
	return L
end

-- 의술 (교정 미니게임 = 한의학 치료법). 기본 골절 교정이라 실습생부터 전부 가능
Config.Techniques = {
	hold = { name = "지압", fee = 60 },
	dial = { name = "경추 교정", fee = 90 },
	beat = { name = "발목 교정", fee = 120 },
	swing = { name = "추나요법", fee = 160 },
	reflex = { name = "정골 교정", fee = 200 },
	-- 2층 시술실 (TYCOON 이면 rank = 필요한 계급 번호)
	needle = { name = "미용침", fee = 260, rank = 2, beauty = true },
	cup = { name = "부항", fee = 220, rank = 2, beauty = true },
	moxa = { name = "뜸", fee = 240, rank = 2, beauty = true },
}

-- 의사 계급 (경험치 xp 기준). 기본 교정(위 5가지)은 실습생부터 전부 가능
-- unlock: 상위 계급 미용 시술 (전용 침대 업그레이드 필요 · 준비 중)
Config.Ranks = {
	{ name = "실습생", xp = 0 },
	{ name = "인턴", xp = 40, unlock = "미용침", ready = true },
	{ name = "레지던트", xp = 120, unlock = "미용뜸" },
	{ name = "전문의", xp = 250, unlock = "미용 부항" },
	{ name = "명의", xp = 450, unlock = "미용 추나" },
}

function Config.rankOf(xp)
	local r = 1
	for i, rk in ipairs(Config.Ranks) do
		if (xp or 0) >= rk.xp then
			r = i
		end
	end
	return r, Config.Ranks[r]
end

function Config.knowsTech(xp, tech)
	-- 기본 의술은 계급 상관없이 가능. 미용 시술만 계급 필요
	local t = Config.Techniques[tech]
	if not t then
		return false
	end
	if not Config.TYCOON then
		return true
	end
	return Config.rankOf(xp) >= (t.rank or 1)
end

function Config.techRank(tech)
	local t = Config.Techniques[tech]
	local r = t and t.rank or 1
	return r, Config.Ranks[r]
end

-- 진료비/경험치. stats = {perfect, soft, hurt, wrong}
function Config.payFor(fix, stats, pharmacy)
	local t = Config.Techniques[fix] or Config.Techniques.hold
	local mistakes = (stats.hurt or 0) + (stats.wrong or 0)
	local fee = t.fee + (stats.perfect or 0) * 10 - mistakes * 10
	fee = math.max(20, fee)
	if pharmacy then
		fee = math.floor(fee * 1.5)
	end
	local xp = 10 + (stats.perfect or 0) * 2
	local gems = mistakes == 0 and 1 or 0
	if not Config.TYCOON then
		return 0, xp, 0
	end
	return fee, xp, gems
end

-- 인테리어 가게: 큰 공사(돈 💰)
Config.Upgrades = {
	{ id = "led", name = "LED 간판", price = 800, desc = "손님 30% 더 자주" },
	{ id = "bed2", name = "침대 추가", price = 1500, desc = "손님 2명 동시에" },
	{ id = "pharmacy", name = "2층 약국", price = 3000, desc = "진료비 +50%" },
	{ id = "acu", name = "침술실", price = 2000, desc = "미용침 손님 · 인턴부터" },
}
-- 데코(보석 💎). slot 마다 하나 장착
Config.Decor = {
	{ id = "bed_mint", slot = "bed", name = "민트 침대", gems = 0, color = "aad6c4", material = "Fabric" },
	{ id = "bed_cherry", slot = "bed", name = "체리 침대", gems = 15, color = "d6505a", material = "Fabric" },
	{ id = "bed_lavender", slot = "bed", name = "라벤더 침대", gems = 15, color = "b9a6e0", material = "Fabric" },
	{ id = "bed_gold", slot = "bed", name = "황금 침대", gems = 40, color = "e6c25a", material = "Foil" },
	{ id = "cab_wood", slot = "cabinet", name = "원목 약서랍장", gems = 0, color = "c49668", material = "Wood" },
	{ id = "cab_ebony", slot = "cabinet", name = "흑단 약서랍장", gems = 20, color = "4a3428", material = "Wood" },
	{ id = "cab_pearl", slot = "cabinet", name = "자개 약서랍장", gems = 50, color = "dfe8ee", material = "Marble" },
	{ id = "part_ivory", slot = "partition", name = "아이보리 칸막이", gems = 0, color = "f0ece2", material = "SmoothPlastic" },
	{ id = "part_hanji", slot = "partition", name = "한지 병풍", gems = 15, color = "f4e6c4", material = "Fabric" },
	{ id = "part_bamboo", slot = "partition", name = "대나무 칸막이", gems = 30, color = "8fb36a", material = "Wood" },
	{ id = "floor_wood", slot = "floor", name = "원목 바닥", gems = 0, color = "966842", material = "WoodPlanks" },
	{ id = "floor_ondol", slot = "floor", name = "장판 바닥", gems = 20, color = "d9a862", material = "SmoothPlastic" },
	{ id = "floor_marble", slot = "floor", name = "대리석 바닥", gems = 35, color = "e8e4dc", material = "Marble" },
}
Config.DecorById = {}
Config.DecorDefault = {}
for _, d in ipairs(Config.Decor) do
	Config.DecorById[d.id] = d
	if d.gems == 0 then
		Config.DecorDefault[d.slot] = d.id
	end
end
Config.UpgradeById = {}
for _, u in ipairs(Config.Upgrades) do
	Config.UpgradeById[u.id] = u
end

-- 보석 충전 상품 (Creator Dashboard 에서 만든 Developer Product id). 비어 있으면 충전 버튼 숨김
Config.GemProducts = {
	-- { id = 0, gems = 50, label = "💎 50" },
}

-- 환자용 의료보험. 치료 끝날 때마다 보험금. 너무 자주 타면 의심도↑ → 100 넘으면 지급 거절
Config.Insurance = {
	{ id = "none", name = "무보험", price = 0, payout = 0 },
	{ id = "basic", name = "실속 보험", price = 120, payout = 40 },
	{ id = "plus", name = "든든 보험", price = 600, payout = 150 },
	{ id = "premium", name = "프리미엄 보험", price = 2500, payout = 450 },
	{ id = "vip", name = "VIP 종합보험", price = 8000, payout = 1300 },
}
Config.InsuranceById = {}
for i, t in ipairs(Config.Insurance) do
	t.index = i
	Config.InsuranceById[t.id] = t
end
Config.SUSPICION_PER_CLAIM = 30
Config.SUSPICION_DECAY = 0.5 -- 초당
Config.FIRST_HAZARD_BONUS = 40 -- 처음 찾은 위험

-- 마을 가게 위치
Config.Shops = {
	interior = Vector3.new(-105, 0, 86),
	insurance = Vector3.new(105, 0, 86),
}

-- 위험요소 겉모습용 무료 모델 (Creator Store). 서버가 InsertService 로 불러와 임시 도형 대신 씀
-- 못 불러오면 임시 도형 그대로
Config.HazardAssets = {
	goal = 10189652023, -- 축구 골대
	ball = 14736820577, -- 축구공
	banana = 97181332392455, -- 바나나 껍질
	bike = 91358100215341, -- 자전거
}

Config.HazardById = {}
for i, h in ipairs(Config.Hazards) do
	h.index = i
	Config.HazardById[h.id] = h
end

-- 도감 id "hazard_bike" → 위험 데이터 (bones 가 있어서 soundsForPatient 에 그대로 씀)
function Config.hazardPatient(pid)
	if type(pid) == "string" and string.sub(pid, 1, 7) == "hazard_" then
		return Config.HazardById[string.sub(pid, 8)]
	end
	return nil
end

-- 다친 플레이어를 "환자 데이터"로 (의사의 진찰/교정 화면에서 NPC 환자와 똑같이 쓰기 위해)
function Config.injuryPatientData(hazardId, displayName)
	local h = Config.HazardById[hazardId]
	if not h then
		return nil
	end
	local j = Config.Joints[h.joint]
	return {
		id = "hazard_" .. h.id,
		who = displayName .. " (" .. h.name .. ")",
		ko = h.ko,
		en = h.en,
		part = j.name,
		done = "고마워요 선생님! 이제 하나도 안 아파요",
		joint = j,
		fix = j.fix,
		bones = h.bones,
		hazard = h.id,
	}
end

return Config
