-- 클라이언트 시작점: 게임 흐름
-- 타이틀 → 한의원(1인칭) → 진찰/아픈 곳 찾기 → 교정 → 결과 → 다음 환자 → 별점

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
local cur = 1 -- 지금(다음) 진료할 환자 번호
local patients = {} -- index → PatientCtl
local total = { perfect = 0, soft = 0, hurt = 0, wrong = 0 }
local guided = false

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
	Hud.setQueue("대기 환자 " .. (N - cur + 1) .. "명")
	Hud.setHint("진료 침대 옆에서 [E]를 눌러 맨 앞 환자를 부르세요")
	if bedPrompt then
		bedPrompt.Enabled = true
	end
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
	local patient = patients[cur]
	if not patient then
		return
	end
	state = "exam"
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
	-- 뒤 환자들 한 칸씩 앞으로
	cur = cur + 1
	shiftQueue()
	cur = cur - 1

	local data = patient.data
	Hud.setChip("STEP 1 · SEARCH WRONG POINT", Color3.fromRGB(150, 50, 40))
	Hud.setQueue("환자 " .. cur .. " / " .. N .. " · " .. data.who)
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

	method.run({
		hud = Hud,
		cam = CamCtl,
		patient = patient,
		stats = stats,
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

showResult = function(patient)
	state = "result"
	local data = patient.data
	total.perfect = total.perfect + stats.perfect
	total.soft = total.soft + stats.soft
	total.hurt = total.hurt + stats.hurt
	Hud.showBubble(nil, data.done, nil)
	Hud.setHint(nil)
	task.wait(1.2)
	Hud.hideBubble()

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

-- 침대의 [E] 버튼
task.spawn(function()
	local clinic = workspace:WaitForChild("Clinic")
	local bed = clinic:WaitForChild("Interior"):WaitForChild("TreatmentBed")
	bedPrompt = bed:WaitForChild("Mattress"):WaitForChild("CallPrompt")
	bedPrompt.Enabled = state == "clinic"
	bedPrompt.Triggered:Connect(function(who)
		if who == player then
			Sfx.play("tap", 0.6)
			startExam()
		end
	end)
end)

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
	return templates ~= nil and workspace:FindFirstChild("Clinic") ~= nil and player.Character ~= nil
end

Title.run(playerGui, ready, function()
	state = "loading"
	-- 한의원 배경음 (조용한 룸톤)
	Sfx.loop("ambient", 0.6)
	spawnPatients()
	Hud.fade(1, 0.01)
	-- 입구 바로 앞에서 시작
	local char = character()
	char:PivotTo(CFrame.lookAt(L.spawn + Vector3.new(0, 3, -10), L.spawn + Vector3.new(0, 3, -30)))
	enterClinic()
	Hud.fade(0, 0.6)
	-- 타이틀 화면에 가려졌을 수 있으니 한 번 더 표시
	if soundError then
		Hud.showError("소리를 불러오지 못했어요:\n" .. soundError)
	end
end)

-- 캐릭터가 다시 생기면(사망 등) 1인칭 유지
player.CharacterAdded:Connect(function()
	if state == "clinic" then
		task.wait(0.2)
		CamCtl.exit()
	end
end)

