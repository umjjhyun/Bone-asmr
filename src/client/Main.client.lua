-- 클라이언트 시작점: 게임 흐름
-- 타이틀 → 역할 고르기
--   의사: 한의원(1인칭) → 진찰/아픈 곳 찾기 → 교정 → 결과 → 다음 환자 → 별점
--         다친 플레이어가 침대에 누우면 그 환자를 먼저 진찰
--   환자: PatientMode.lua (마을에서 위험 찾기 → 다침 → 침대 → 치료)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local L = Config.Layout

local Hud = require(script.Parent:WaitForChild("Hud"))
local Title = require(script.Parent:WaitForChild("Title"))
local CamCtl = require(script.Parent:WaitForChild("CamCtl"))
local PatientCtl = require(script.Parent:WaitForChild("PatientCtl"))
local Search = require(script.Parent:WaitForChild("Search"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Collection = require(script.Parent:WaitForChild("Collection"))
local RoleSelect = require(script.Parent:WaitForChild("RoleSelect"))
local PatientMode = require(script.Parent:WaitForChild("PatientMode"))

-- 교정 방식들 (Config.Patients[n].fix 이름 → 모듈)
local fixFolder = script.Parent:WaitForChild("fix")
local FixMethods = {
	hold = require(fixFolder:WaitForChild("Hold")), -- 허리: 꾹 누르기
	reflex = require(fixFolder:WaitForChild("Reflex")), -- 무릎: 반사망치 바
	swing = require(fixFolder:WaitForChild("Swing")), -- 어깨: 망치 내려치기
	dial = require(fixFolder:WaitForChild("Dial")), -- 목: 목 돌리기 다이얼
	beat = require(fixFolder:WaitForChild("Beat")), -- 발목: 리듬 링
}

-- 기본 이동 조작 켜고 끄기
local controls = nil
pcall(function()
	local PlayerModule = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
	controls = PlayerModule:GetControls()
end)
local function setControls(on)
	if controls then
		if on then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end

local N = #Config.Patients
local state = "title"
local role = nil -- "doctor" | "patient"
local myClinic = nil -- 의사가 맡은 한의원 번호
local clinicFolder = nil
local treatingPlayer = nil -- 지금 진찰 중인 플레이어 환자 정보
local cur = 1 -- 지금(다음) 진료할 환자 번호
local patients = {} -- index → PatientCtl
local total = { perfect = 0, soft = 0, hurt = 0, wrong = 0 }
local guided = false

local function remote(name)
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
end

-- 침대에 다친 플레이어가 누워 있나
local function occupantWaiting()
	return clinicFolder ~= nil
		and (clinicFolder:GetAttribute("Occupant") or 0) ~= 0
		and not clinicFolder:GetAttribute("Treating")
end

local function character()
	local char = player.Character or player.CharacterAdded:Wait()
	return char
end

----------------------------------------------------------------
-- 환자 줄 세우기
----------------------------------------------------------------
local function spawnPatients()
	for _, p in pairs(patients) do
		p:destroy()
	end
	patients = {}
	for i = 1, N do
		local p = PatientCtl.spawn(i)
		if p then
			patients[i] = p
			p:placeInQueue(i, true)
		end
	end
end

local function shiftQueue()
	for i = cur, N do
		local p = patients[i]
		if p then
			p:placeInQueue(i - cur + 1, false)
		end
	end
end

----------------------------------------------------------------
-- 한의원 (1인칭으로 돌아다니기)
----------------------------------------------------------------
local bedPrompt = nil

local function enterClinic()
	state = "clinic"
	CamCtl.exit()
	UserInputService.MouseIconEnabled = true
	Hud.hideBubble()
	Hud.hideFixButton()
	Hud.setStatus(nil)
	Hud.setChip("CLINIC · 한의원")
	Collection.setEnabled(true)
	Hud.setQueue("대기 환자 " .. math.max(0, N - cur + 1) .. "명")
	if occupantWaiting() then
		Hud.setHint("다친 플레이어 환자가 침대에 누워 있어요! 침대 옆에서 [E]를 눌러 진찰하세요")
	else
		Hud.setHint("진료 침대 옆에서 [E]를 눌러 맨 앞 환자를 부르세요")
	end
	treatingPlayer = nil
	pcall(function()
		remote("DoctorBusy"):FireServer(false)
	end)
	if not guided then
		guided = true
		setControls(false)
		Hud.guide(function()
			setControls(true)
		end)
	else
		setControls(true)
	end
end

----------------------------------------------------------------
-- 진찰 → 아픈 곳 찾기 → 교정
----------------------------------------------------------------
local stats = nil
local startFix, showResult, setupExam, runSearch

local function startExam()
	if state ~= "clinic" then
		return
	end
	local patient = nil
	if occupantWaiting() then
		-- 다친 플레이어 환자 먼저
		state = "exam"
		local ok, res = pcall(function()
			return remote("StartTreat"):InvokeServer()
		end)
		local pl = ok and type(res) == "table" and Players:GetPlayerByUserId(res.userId)
		local data = pl and Config.injuryPatientData(res.hazard, res.name)
		if pl and pl.Character and data then
			treatingPlayer = { player = pl, hazard = res.hazard }
			patient = PatientCtl.fromCharacter(pl.Character, data)
		else
			state = "clinic"
			return
		end
	else
		patient = patients[cur]
		if not patient then
			return
		end
		state = "exam"
		pcall(function()
			remote("DoctorBusy"):FireServer(true)
		end)
	end
	Collection.setEnabled(false)
	if bedPrompt then
		bedPrompt.Enabled = false
	end
	setControls(false)
	stats = { perfect = 0, soft = 0, hurt = 0, wrong = 0, collected = {} }

	Hud.fade(1, 0.35)
	-- 준비 중 오류가 나도 화면이 검게 멈추지 않도록 보호
	local ok, err = xpcall(function()
		setupExam(patient)
	end, debug.traceback)
	if not ok then
		Hud.showError("진찰 준비 중 오류:\n" .. tostring(err))
		CamCtl.exit()
		Hud.fade(0, 0.35)
		state = "clinic"
		enterClinic()
		return
	end
	Hud.fade(0, 0.35)
	runSearch(patient)
end

setupExam = function(patient)
	-- 의사는 침대 옆에, 환자는 침대 위로
	local char = character()
	char:PivotTo(L.doctorSpot)
	patient:layOnBed()
	local th0 = Config.TH0 * (1 + (math.random() * 2 - 1) * Config.TH0_RANDOM)
	patient:setTheta(th0)
	patient.shownTheta = th0
	patient:updatePose(1)
	CamCtl.enter(CFrame.lookAt(L.examCameraPos, L.examCameraFocus), 50)
	local data = patient.data
	if patient.isPlayer then
		Hud.setQueue("플레이어 환자 · " .. data.who)
	else
		-- 뒤 환자들 한 칸씩 앞으로
		cur = cur + 1
		shiftQueue()
		cur = cur - 1
		Hud.setQueue("환자 " .. cur .. " / " .. N .. " · " .. data.who)
	end
	Hud.setChip("STEP 1 · SEARCH WRONG POINT", Color3.fromRGB(150, 50, 40))
	Hud.setHint("돋보기를 움직여 아픈 곳을 찾으세요 — 가까울수록 붉게 달아올라요. 찾았다 싶으면 클릭!")
	-- 말풍선은 환자 머리 위를 따라다님
	local head = patient.model:FindFirstChild("Head")
	Hud.setBubbleAnchor(function()
		if head and head.Parent then
			return head.Position + Vector3.new(0, 0.8, 0)
		end
		return L.examCameraFocus
	end)
	Hud.showBubble(data.who, data.ko, data.en)
end

runSearch = function(patient)
	local data = patient.data
	local revertToken = 0
	Search.run({
		hud = Hud,
		patient = patient,
		onWrong = function()
			stats.wrong = stats.wrong + 1
			total.wrong = total.wrong + 1
			CamCtl.shake(0.6)
			Sfx.play("hurt", 0.9)
			patient:flinch()
			Hud.showBubble(nil, "아얏! 거긴 아니에요…", "Ouch! Not there…")
			revertToken = revertToken + 1
			local my = revertToken
			task.delay(1.2, function()
				if state == "exam" and my == revertToken then
					Hud.showBubble(nil, data.ko, data.en)
				end
			end)
		end,
		onFound = function(finishSearch)
			revertToken = revertToken + 1
			Sfx.play("chime", 0.7)
			Hud.showBubble(nil, "네, 바로 거기예요!", "Yes, right there!")
			Hud.setHint("찾았다! 오른쪽 아래 Fix 버튼을 눌러 교정해 봅시다.")
			Hud.showFixButton(function()
				finishSearch()
				local ok, err = xpcall(function()
					startFix(patient)
				end, debug.traceback)
				if not ok then
					Hud.showError("교정 시작 중 오류:\n" .. tostring(err))
				end
			end)
		end,
	})
end

startFix = function(patient)
	state = "fix"
	local data = patient.data
	local method = FixMethods[data.fix] or FixMethods.hold
	Hud.setChip("STEP 2 · FIX · " .. data.part .. " · " .. (method.title or ""), Color3.fromRGB(46, 110, 86))
	Hud.setHint(method.hint or "탭!")
	Hud.showBubble(nil, data.ko, data.en)
	-- 아픈 곳 가까이로 카메라 이동
	local focus = patient:painPosition()
	CamCtl.moveTo(CFrame.lookAt(focus + Vector3.new(0.4, 6.5, 5), focus), 0.7)

	local onFx = nil
	if patient.isPlayer then
		-- 누워 있는 플레이어에게도 같은 소리/효과가 가도록 서버로
		local fx = remote("TreatFx")
		onFx = function(q, key, theta)
			fx:FireServer(q, key, theta)
		end
	end
	method.run({
		hud = Hud,
		cam = CamCtl,
		patient = patient,
		stats = stats,
		onFx = onFx,
		onHurt = function()
			Hud.showBubble(nil, "으아악! 살살 해주세요!", "Ouch! Gently, please!")
			task.delay(1, function()
				if state == "fix" then
					Hud.showBubble(nil, data.ko, data.en)
				end
			end)
		end,
		onDone = function()
			showResult(patient)
		end,
	})
end

----------------------------------------------------------------
-- 결과 / 하루 끝
----------------------------------------------------------------
local function showEnd()
	Collection.setEnabled(true)
	state = "end"
	pcall(function()
		remote("DoctorBusy"):FireServer(false)
	end)
	Hud.setChip(nil)
	Hud.setQueue(nil)
	Hud.setHint(nil)
	Hud.hideBubble()
	local pen = total.hurt + total.wrong
	local stars = Config.starsFor(pen)
	local s = ""
	for i = 1, 3 do
		s = s .. (i <= stars and "★" or "☆")
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes and remotes:FindFirstChild("DayFinished") then
		remotes.DayFinished:FireServer(stars, N)
	end
	Hud.card({
		kick = "오늘의 진료 끝",
		text = "환자 " .. N .. "명 모두 완치  " .. s,
		stat = "완벽한 교정 " .. total.perfect .. "회 · 약한 교정 " .. total.soft .. "회 · 실수 " .. pen .. "회",
		button = "다시 하기",
		onClick = function()
			Hud.fade(1, 0.35)
			cur = 1
			total = { perfect = 0, soft = 0, hurt = 0, wrong = 0 }
			spawnPatients()
			enterClinic()
			Hud.fade(0, 0.35)
		end,
	})
end

-- 다친 플레이어 치료 끝
local function showPlayerResult(patient)
	local data = patient.data
	remote("TreatDone"):FireServer()
	local keys, names = {}, {}
	for _, s in ipairs(Config.BoneSounds) do
		if stats.collected[s.key] then
			table.insert(keys, s.key)
			table.insert(names, Config.BoneKindName[s.kind] .. " " .. string.sub(s.key, -1))
		end
	end
	local fresh = Collection.add(data.id, keys)
	Collection.bounce()
	task.wait(0.4)
	CamCtl.exit()
	Hud.card({
		kick = "플레이어 환자 치료 완료!",
		text = "“" .. data.done .. "”",
		stat = data.who
			.. "\n완벽한 교정 "
			.. stats.perfect
			.. "회 · 약한 교정 "
			.. stats.soft
			.. "회 · 실수 "
			.. (stats.hurt + stats.wrong)
			.. "회"
			.. (#names > 0 and ("\n수집한 뼈소리: " .. table.concat(names, " · ") .. (fresh > 0 and ("  (새 소리 " .. fresh .. "개!)") or "")) or ""),
		button = "진료 계속하기",
		onClick = function()
			if cur > N then
				showEnd()
			else
				enterClinic()
			end
		end,
	})
end

showResult = function(patient)
	state = "result"
	local data = patient.data
	Hud.showBubble(nil, data.done, nil)
	Hud.setHint(nil)
	task.wait(1.2)
	Hud.hideBubble()
	if patient.isPlayer then
		showPlayerResult(patient)
		return
	end
	total.perfect = total.perfect + stats.perfect
	total.soft = total.soft + stats.soft
	total.hurt = total.hurt + stats.hurt

	-- 환자가 미니어처가 되어 도감(책)으로 빨려 들어감
	local keys = {}
	local names = {}
	for _, s in ipairs(Config.BoneSounds) do
		if stats.collected[s.key] then
			table.insert(keys, s.key)
			table.insert(names, Config.BoneKindName[s.kind] .. " " .. string.sub(s.key, -1))
		end
	end
	Collection.setEnabled(true)
	pcall(function()
		Collection.suckIn(patient, Hud)
	end)
	local fresh = Collection.add(data.id, keys)
	task.wait(0.5)

	local got
	if #names > 0 then
		got = "\n수집한 뼈소리: " .. table.concat(names, " · ") .. (fresh > 0 and ("  (새 소리 " .. fresh .. "개!)") or "")
	else
		got = "\n완벽한 교정을 하면 이 환자의 뼈소리를 모을 수 있어요"
	end
	Hud.card({
		kick = "치료 완료 · 도감 등록!",
		text = "“" .. data.done .. "”",
		stat = "완벽한 교정 "
			.. stats.perfect
			.. "회 · 약한 교정 "
			.. stats.soft
			.. "회 · 실수 "
			.. (stats.hurt + stats.wrong)
			.. "회"
			.. got,
		button = cur >= N and "오늘의 결과 보기" or "다음 환자 부르기",
		onClick = function()
			Hud.fade(1, 0.35)
			patient:destroy()
			patients[cur] = nil
			cur = cur + 1
			if cur > N then
				CamCtl.exit()
				Hud.fade(0, 0.35)
				showEnd()
				return
			end
			enterClinic()
			Hud.fade(0, 0.35)
		end,
	})
end

----------------------------------------------------------------
-- 시작
----------------------------------------------------------------
Hud.init(playerGui)
Collection.init(Hud.gui())

-- 소리 미리 불러오기 (실패하면 이유를 화면에 표시)
local soundError = nil
Sfx.preload(function(failed)
	soundError = failed
	if failed then
		Hud.showError("소리를 불러오지 못했어요:\n" .. failed)
	else
		print("[BoneASMR] 소리 불러오기 성공")
	end
end)

-- 한의원 3곳의 침대 [E] 버튼: 내 역할/상태에 맞는 것만 내 화면에서 켬
local prompts = {} -- i → { folder, call, treat }
task.spawn(function()
	for i = 1, Config.CLINIC_COUNT do
		local folder = workspace:WaitForChild("Clinic" .. i)
		local mattress = folder:WaitForChild("Interior"):WaitForChild("TreatmentBed"):WaitForChild("Mattress")
		local call = mattress:WaitForChild("CallPrompt")
		local treat = mattress:WaitForChild("TreatPrompt")
		call.Enabled = false
		treat.Enabled = false
		prompts[i] = { folder = folder, call = call, treat = treat }
		call.Triggered:Connect(function(who)
			if who == player and role == "doctor" and i == myClinic then
				Sfx.play("tap", 0.6)
				startExam()
			end
		end)
		treat.Triggered:Connect(function(who)
			if who == player and role == "patient" then
				Sfx.play("tap", 0.6)
				remote("RequestBed"):FireServer(i)
			end
		end)
	end
	while true do
		for i, pr in pairs(prompts) do
			local f = pr.folder
			local occupied = (f:GetAttribute("Occupant") or 0) ~= 0
			pr.call.Enabled = role == "doctor" and i == myClinic and state == "clinic"
			pr.call.ActionText = occupantWaiting() and "다친 환자 진찰하기" or "다음 환자 부르기"
			pr.treat.Enabled = role == "patient"
				and PatientMode.isInjured()
				and not occupied
				and not f:GetAttribute("Busy")
		end
		task.wait(0.25)
	end
end)

-- 서버 알림
task.spawn(function()
	remote("Notify").OnClientEvent:Connect(function(kind, a, b, c)
		if role == "patient" then
			PatientMode.onNotify(kind, a, b, c)
			return
		end
		if role ~= "doctor" then
			return
		end
		if kind == "PatientWaiting" then
			local h = Config.HazardById[b]
			Sfx.play("chime", 0.7)
			Hud.popText(
				"🚑 다친 환자 도착! " .. (h and h.icon or ""),
				workspace.CurrentCamera.ViewportSize / 2 + Vector2.new(0, -120),
				Color3.fromRGB(255, 226, 150),
				30
			)
			if state == "clinic" then
				Hud.setHint(
					tostring(a)
						.. " 님이 "
						.. (h and h.name or "")
						.. "(으)로 다쳐서 침대에 누웠어요! 침대 옆에서 [E] — "
						.. Config.SELF_TREAT_WAIT
						.. "초 안에 시작하세요"
				)
			end
		elseif kind == "PatientLeft" then
			if state == "clinic" then
				enterClinic()
			elseif treatingPlayer then
				Hud.setHint(tostring(a))
			end
		end
	end)
end)

PatientMode.init({ setControls = setControls, fixMethods = FixMethods })

-- 타이틀 동안에는 건물 정면을 비추는 카메라
character()
setControls(false)
CamCtl.enter(CFrame.lookAt(L.titleCameraPos, L.titleCameraFocus), 60)
task.spawn(function()
	local t = 0
	while state == "title" do
		t = t + task.wait()
		local a = math.sin(t * 0.15) * 0.25
		local offset = CFrame.Angles(0, a, 0) * (L.titleCameraPos - L.titleCameraFocus)
		CamCtl.moveTo(CFrame.lookAt(L.titleCameraFocus + offset, L.titleCameraFocus), 0.01)
	end
end)

local function ready()
	local templates = ReplicatedStorage:FindFirstChild("PatientTemplates")
	return templates ~= nil and workspace:FindFirstChild("Clinic" .. Config.CLINIC_COUNT) ~= nil and player.Character ~= nil
end

-- 의사로 시작
local function startDoctor(index)
	role = "doctor"
	myClinic = index
	clinicFolder = workspace:WaitForChild("Clinic" .. index)
	L = Config.clinicLayout(index)
	PatientCtl.setLayout(L)
	CamCtl.setDefaultMode(Enum.CameraMode.LockFirstPerson)
	Collection.setRole("doctor")
	spawnPatients()
	Hud.fade(1, 0.01)
	-- 내 한의원 입구 바로 앞에서 시작
	local char = character()
	char:PivotTo(CFrame.lookAt(L.spawn + Vector3.new(0, 3, -10), L.spawn + Vector3.new(0, 3, -30)))
	enterClinic()
	Hud.fade(0, 0.6)
end

Title.run(playerGui, ready, function()
	state = "role"
	-- 배경음 (조용한 룸톤)
	Sfx.loop("ambient", 0.6)
	-- 타이틀 화면에 가려졌을 수 있으니 한 번 더 표시
	if soundError then
		Hud.showError("소리를 불러오지 못했어요:\n" .. soundError)
	end
	RoleSelect.run(Hud.gui(), function(chosen, index)
		if chosen == "doctor" then
			startDoctor(index)
		else
			role = "patient"
			state = "patient"
			Hud.fade(1, 0.01)
			PatientMode.start()
			Hud.fade(0, 0.6)
		end
	end)
end)

-- 캐릭터가 다시 생기면(사망 등) 1인칭 유지
player.CharacterAdded:Connect(function()
	if role == "patient" then
		PatientMode.onRespawn()
	elseif state == "clinic" then
		task.wait(0.2)
		CamCtl.exit()
	end
end)

