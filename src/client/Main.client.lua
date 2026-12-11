-- 클라이언트 시작점: 게임 흐름
-- 타이틀 → 역할 고르기
--   의사: 한의원 배정 → 문 표지판 OPEN → 손님이 한 명씩 옴(Customers.lua) → 침대 [E] 진찰
--         → 아픈 곳 찾기 → 교정(의술) → 경험치/계급 (2층 시술실: 미용침/부항/뜸은 바로 시술)
--         다친 플레이어가 침대에 누우면 그 환자 먼저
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
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local PatientMode = require(script.Parent:WaitForChild("PatientMode"))
local InjuryPose = require(script.Parent:WaitForChild("InjuryPose"))
local Customers = require(script.Parent:WaitForChild("Customers"))
local Shop = require(script.Parent:WaitForChild("Shop"))
local Voice = require(script.Parent:WaitForChild("Voice"))
InjuryPose.start()
Voice.start()

-- 교정 방식들 (Config.Patients[n].fix 이름 → 모듈)
local fixFolder = script.Parent:WaitForChild("fix")
local FixMethods = {
	hold = require(fixFolder:WaitForChild("Hold")), -- 허리: 꾹 누르기
	reflex = require(fixFolder:WaitForChild("Reflex")), -- 무릎: 반사망치 바
	swing = require(fixFolder:WaitForChild("Swing")), -- 어깨: 망치 내려치기
	dial = require(fixFolder:WaitForChild("Dial")), -- 목: 목 돌리기 다이얼
	beat = require(fixFolder:WaitForChild("Beat")), -- 발목: 리듬 링
	needle = require(fixFolder:WaitForChild("Needle")), -- 2층: 미용침
	cup = require(fixFolder:WaitForChild("Cup")), -- 2층: 부항 (드래그로 우수수 떼기)
	moxa = require(fixFolder:WaitForChild("Moxa")), -- 2층: 뜸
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

local state = "title"
local role = nil -- "doctor" | "patient"
local myClinic = nil -- 의사가 맡은 한의원 번호
local clinicFolder = nil
local treatingPlayer = nil -- 지금 진찰 중인 플레이어 환자 정보
local treatingDemo = nil -- 2층 침대에 누운 플레이어 환자 시술 중 { player, b }
local examBed = 1 -- 지금 진찰 중인 침대
local guided = false

local function remote(name)
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
end

-- 1번 침대에 다친 플레이어가 누워 있나
local function occupantWaiting()
	return clinicFolder ~= nil
		and (clinicFolder:GetAttribute("Occupant") or 0) ~= 0
		and not clinicFolder:GetAttribute("Treating")
end

-- 침대 앞에 손님이 서 있나
local function customerWaiting()
	if not myClinic then
		return false
	end
	for b = 1, Config.BED_COUNT do
		local m = Customers.mattressOf(myClinic, b)
		if m and (m:GetAttribute("Customer") or 0) ~= 0 and not m:GetAttribute("Treating") then
			return true
		end
	end
	return false
end

local function character()
	local char = player.Character or player.CharacterAdded:Wait()
	return char
end

----------------------------------------------------------------
-- 한의원 (1인칭으로 돌아다니기)
----------------------------------------------------------------
local function enterClinic()
	state = "clinic"
	CamCtl.exit()
	UserInputService.MouseIconEnabled = true
	Hud.hideBubble()
	Hud.hideFixButton()
	Hud.setStatus(nil)
	Hud.setChip("CLINIC · 한의원 " .. tostring(myClinic) .. "호점")
	Collection.setEnabled(true)
	local open = clinicFolder and clinicFolder:GetAttribute("Open")
	Hud.setQueue(open and "OPEN · 영업 중" or "CLOSED · 문 닫음")
	if occupantWaiting() then
		Hud.setHint("다친 플레이어 대기 중 · 1번 침대 옆에서 [E]")
	elseif customerWaiting() then
		Hud.setHint("손님 대기 중 · 침대 옆에서 [E] · 40초 지나면 화나서 감\n2층 시술실(미용침 · 부항 · 뜸)은 오른쪽 바깥 계단")
	elseif open then
		Hud.setHint("손님 기다리는 중 · 남은 시간은 침대 위에")
	else
		Hud.setHint("문 옆 표지판 [F] · OPEN 하면 손님이 옴")
	end
	treatingPlayer = nil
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

local function startExam(b)
	if state ~= "clinic" then
		return
	end
	b = b or 1
	local patient = nil
	state = "exam"
	treatingDemo = nil
	Tutorial.mark("exam")
	local mat = Customers.mattressOf(myClinic, b)
	if Config.isUpstairs(b) and mat and (mat:GetAttribute("Player") or 0) ~= 0 then
		-- 2층 침대에 누운 플레이어 환자
		local ok, uid = pcall(function()
			return remote("StartDemoTreat"):InvokeServer(b)
		end)
		local pl = ok and type(uid) == "number" and Players:GetPlayerByUserId(uid)
		local area = mat:GetAttribute("NeedleArea")
		local data = pl and Config.demoData(Config.BedTech[b], pl.DisplayName, area ~= "" and area or nil)
		if not pl or not pl.Character or not data then
			state = "clinic"
			return
		end
		data.ko = "잘 부탁드려요!"
		data.en = "Please go ahead!"
		treatingDemo = { player = pl, b = b }
		patient = PatientCtl.fromCharacter(pl.Character, data)
	elseif b == 1 and occupantWaiting() then
		-- 다친 플레이어 환자 먼저
		local ok, res = pcall(function()
			return remote("StartTreat"):InvokeServer()
		end)
		if ok and type(res) == "table" and res.error then
			Hud.popText(res.error, workspace.CurrentCamera.ViewportSize / 2, Color3.fromRGB(255, 120, 100), 26)
			Hud.setHint(res.error)
			state = "clinic"
			return
		end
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
		local ok, cust = pcall(function()
			return remote("StartCustomer"):InvokeServer(b)
		end)
		if not ok or type(cust) ~= "number" then
			state = "clinic"
			return
		end
		patient = Customers.take(myClinic, b) or PatientCtl.spawn(cust, Config.bedLayout(myClinic, b))
		if not patient then
			state = "clinic"
			return
		end
	end
	examBed = b
	L = Config.bedLayout(myClinic, b)
	PatientCtl.setLayout(L)
	Collection.setEnabled(false)
	Shop.close()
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
	if patient.data.beauty then
		-- 미용침: 아픈 곳 찾기 없이 바로 시술
		startFix(patient)
	else
		runSearch(patient)
	end
end

setupExam = function(patient)
	-- 의사는 침대 옆에, 환자는 침대 위로
	local char = character()
	char:PivotTo(L.doctorSpot)
	patient:layOnBed()
	local th0 = Config.TH0 * (1 + (math.random() * 2 - 1) * Config.TH0_RANDOM)
	if patient.data.beauty then
		th0 = 0
	end
	patient:setTheta(th0)
	patient.shownTheta = th0
	patient:updatePose(1)
	CamCtl.enter(CFrame.lookAt(L.examCameraPos, L.examCameraFocus), 50)
	local data = patient.data
	if patient.isPlayer then
		Hud.setQueue("플레이어 환자 · " .. data.who)
	else
		Hud.setQueue(examBed .. "번 침대 · " .. data.who)
	end
	if data.beauty then
		Hud.setQueue("침술실 · " .. data.who)
	else
		Hud.setChip("STEP 1 · SEARCH WRONG POINT", Color3.fromRGB(150, 50, 40))
		Hud.setHint("돋보기로 아픈 곳 찾기 · 가까울수록 빨개짐 · 찾으면 클릭")
	end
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
			Hud.showBubble(nil, "네, 거기예요!", "Yes, right there!")
			Hud.setHint("찾음! 오른쪽 아래 Fix")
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
	Tutorial.mark("exam")
	Tutorial.mark("fix")
	local data = patient.data
	local method = FixMethods[data.fix] or FixMethods.hold
	local tech = Config.Techniques[data.fix]
	if data.beauty then
		local tname = tech and tech.name or "미용침"
		if data.fix == "needle" and data.area and data.area ~= "face" then
			tname = "침"
		end
		Hud.setChip(tname .. " · " .. data.part, Color3.fromRGB(150, 70, 120))
	else
		Hud.setChip(
			"STEP 2 · " .. (tech and tech.name or "교정") .. " · " .. data.part .. " · " .. (method.title or ""),
			Color3.fromRGB(46, 110, 86)
		)
	end
	Hud.setHint(method.hint or "탭!")
	Hud.showBubble(nil, data.ko, data.en)
	-- 아픈 곳 가까이로 카메라 이동
	local focus = patient:painPosition()
	CamCtl.moveTo(CFrame.lookAt(focus + Vector3.new(0.4, 6.5, 5), focus), 0.7)

	local onFx = nil
	local relay = nil
	if treatingDemo then
		-- 누워 있는 플레이어 화면에도 침/컵/뜸이 똑같이 보이게
		local dfx = remote("DemoFx")
		relay = function(...)
			dfx:FireServer(...)
		end
	elseif patient.isPlayer then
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
		relay = relay,
		onHurt = function()
			if data.fix == "moxa" then
				Hud.showBubble(nil, "앗 뜨거워요!", "Ow, hot!")
			elseif data.beauty then
				Hud.showBubble(nil, "아야, 따가워요!", "Ow, that stings!")
			else
				Hud.showBubble(nil, "으아악! 살살 해주세요!", "Ouch! Gently, please!")
			end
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
-- 결과: 진료비/경험치, 계급
----------------------------------------------------------------
local function collectedKeys()
	local keys, names = {}, {}
	for _, s in ipairs(Config.BoneSounds) do
		if stats.collected[s.key] then
			table.insert(keys, s.key)
			table.insert(names, Config.BoneKindName[s.kind] .. " " .. string.sub(s.key, -1))
		end
	end
	return keys, names
end

local function payText(res)
	if type(res) ~= "table" then
		return ""
	end
	if not Config.TYCOON then
		return "\nXP +" .. (res.xp or 0)
	end
	local t = "\n💰 +" .. (res.fee or 0) .. "   XP +" .. (res.xp or 0)
	if (res.gems or 0) > 0 then
		t = t .. "   💎 +" .. res.gems .. " (실수 0)"
	end
	return t
end

local function rankUpFx(res)
	if type(res) ~= "table" or not res.rankUp then
		return
	end
	local r = Config.rankOf(player:GetAttribute("XP") or 0)
	local rk = Config.Ranks[r]
	local extra = ""
	if Config.TYCOON and rk.unlock then
		extra = rk.ready and (" · " .. rk.unlock .. " 배움 (침술실)") or (" · " .. rk.unlock .. " (준비 중)")
	end
	task.delay(0.6, function()
		Sfx.play("chime", 1, 0.8)
		Hud.flash(0.4, Color3.fromRGB(255, 226, 150))
		Hud.popText(
			"🎓 " .. res.rankUp .. " 승급" .. (Config.TYCOON and " · 💎 +10" or "") .. extra,
			workspace.CurrentCamera.ViewportSize / 2 + Vector2.new(0, -60),
			Color3.fromRGB(255, 226, 150),
			32
		)
	end)
end

local function mistakeLine()
	return "완벽 "
		.. stats.perfect
		.. " · 약함 "
		.. stats.soft
		.. " · 실수 "
		.. (stats.hurt + stats.wrong)
end

-- 다친 플레이어 치료 끝
local function showPlayerResult(patient)
	local data = patient.data
	local ok, res = pcall(function()
		return remote("TreatDone"):InvokeServer()
	end)
	res = ok and res or nil
	local keys, names = collectedKeys()
	local fresh = Collection.add(data.id, keys)
	Collection.bounce()
	task.wait(0.4)
	CamCtl.exit()
	rankUpFx(res)
	Hud.card({
		kick = "플레이어 환자 치료 끝",
		text = "“" .. data.done .. "”",
		stat = data.who
			.. "\n"
			.. mistakeLine()
			.. payText(res)
			.. (#names > 0 and ("\n모은 뼈소리: " .. table.concat(names, " · ") .. (fresh > 0 and ("  (새 소리 " .. fresh .. "개!)") or "")) or ""),
		button = "진료실로",
		onClick = function()
			enterClinic()
		end,
	})
end

showResult = function(patient)
	Tutorial.mark("result")
	state = "result"
	local data = patient.data
	Hud.showBubble(nil, data.done, nil)
	Hud.setHint(nil)
	task.wait(1.2)
	Hud.hideBubble()
	if treatingDemo then
		local b = treatingDemo.b
		local ok, res = pcall(function()
			return remote("DemoTreatDone"):InvokeServer(b, {
				perfect = stats.perfect,
				soft = stats.soft,
				hurt = stats.hurt,
			})
		end)
		res = ok and res or nil
		InjuryPose.clearOverride(treatingDemo.player)
		treatingDemo = nil
		CamCtl.exit()
		rankUpFx(res)
		Hud.card({
			kick = "플레이어 " .. (Config.Techniques[data.fix] and Config.Techniques[data.fix].name or "시술") .. " 끝",
			text = data.who,
			stat = "완벽 " .. stats.perfect .. " · 약함 " .. stats.soft .. " · 실수 " .. stats.hurt .. payText(res),
			button = "진료실로",
			onClick = function()
				enterClinic()
			end,
		})
		return
	end
	if patient.isPlayer then
		showPlayerResult(patient)
		return
	end
	local ok, res = pcall(function()
		return remote("CustomerDone"):InvokeServer(examBed, {
			perfect = stats.perfect,
			soft = stats.soft,
			hurt = stats.hurt,
			wrong = stats.wrong,
		})
	end)
	res = ok and res or nil

	if data.beauty then
		-- 미용침 손님: 일어나서 문으로 나감 (도감 없음)
		pcall(function()
			local back = {}
			for k = #L.entry, 1, -1 do
				table.insert(back, L.entry[k])
			end
			patient:standFacing(L.standSpot, back[1])
			patient:walkPath(back, 9, function()
				patient:destroy()
			end)
		end)
		task.delay(20, function()
			patient:destroy()
		end)
		rankUpFx(res)
		Hud.card({
			kick = (Config.Techniques[data.fix] and Config.Techniques[data.fix].name or "시술") .. " 끝",
			text = "“" .. data.done .. "”",
			stat = (data.fix == "needle" and ("정확 " .. stats.perfect .. " · 얕음 " .. stats.soft .. " · 따끔 " .. stats.hurt)
				or data.fix == "moxa" and ("따끈 " .. stats.perfect .. " · 미지근 " .. stats.soft .. " · 뜨거움 " .. stats.hurt)
				or ("부항 " .. (data.cups or 6) .. "개"))
				.. payText(res),
			button = "진료실로",
			onClick = function()
				Hud.fade(1, 0.25)
				CamCtl.exit()
				enterClinic()
				Hud.fade(0, 0.25)
			end,
		})
		return
	end

	-- 환자가 미니어처가 되어 도감(책)으로 빨려 들어감
	local keys, names = collectedKeys()
	Collection.setEnabled(true)
	pcall(function()
		Collection.suckIn(patient, Hud)
	end)
	patient:destroy()
	local fresh = Collection.add(data.id, keys)
	task.wait(0.5)
	rankUpFx(res)

	local got
	if #names > 0 then
		got = "\n모은 뼈소리: " .. table.concat(names, " · ") .. (fresh > 0 and ("  (새 소리 " .. fresh .. "개!)") or "")
	else
		got = "\n완벽한 교정 때 뼈소리 수집"
	end
	Hud.card({
		kick = "치료 끝 · 도감 등록",
		text = "“" .. data.done .. "”",
		stat = mistakeLine() .. payText(res) .. got,
		button = "진료실로",
		onClick = function()
			Hud.fade(1, 0.25)
			CamCtl.exit()
			enterClinic()
			Hud.fade(0, 0.25)
		end,
	})
end

----------------------------------------------------------------
-- 시작
----------------------------------------------------------------
Hud.init(playerGui)
Collection.init(Hud.gui())
Shop.init(Hud.gui())
Customers.start()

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

-- 한의원 3곳의 [E]/[F] 버튼: 내 역할/상태에 맞는 것만 내 화면에서 켬
local prompts = {} -- i → { folder, treat, open }
local function bedPrompt(i, b)
	local m = Customers.mattressOf(i, b)
	return m and m:FindFirstChild("CallPrompt"), m
end
local hooked = {}
task.spawn(function()
	for i = 1, Config.CLINIC_COUNT do
		local folder = workspace:WaitForChild("Clinic" .. i)
		local mattress = folder:WaitForChild("Interior"):WaitForChild("TreatmentBed"):WaitForChild("Mattress")
		local treat = mattress:WaitForChild("TreatPrompt")
		local open = folder:WaitForChild("Building"):WaitForChild("DoorSign"):WaitForChild("OpenPrompt")
		treat.Enabled = false
		open.Enabled = false
		prompts[i] = { folder = folder, treat = treat, open = open }
		treat.Triggered:Connect(function(who)
			if who == player and role == "patient" then
				Sfx.play("tap", 0.6)
				remote("RequestBed"):FireServer(i)
			end
		end)
	end
	-- 마을 가게 (타이쿤 모드만)
	local town = workspace:WaitForChild("Town")
	for _, kind in ipairs(Config.TYCOON and { "interior", "insurance" } or {}) do
		local m = town:WaitForChild("Shop_" .. kind)
		local pr = m:WaitForChild("Counter"):WaitForChild("ShopPrompt")
		pr.Triggered:Connect(function(who)
			if who == player and role ~= nil then
				Shop.open(kind)
			end
		end)
	end
	while true do
		for i, pr in pairs(prompts) do
			local f = pr.folder
			local occupied = (f:GetAttribute("Occupant") or 0) ~= 0
			local mine = role == "doctor" and i == myClinic
			pr.open.Enabled = mine
			pr.treat.Enabled = role == "patient"
				and PatientMode.isInjured()
				and not occupied
				and not f:GetAttribute("Busy")
			for b = 1, Config.BED_COUNT do
				local call, m = bedPrompt(i, b)
				if call then
					-- 침대 버튼은 처음 보일 때 한 번만 연결 (2번 침대는 나중에 생김)
					if not hooked[call] then
						hooked[call] = true
						call.Triggered:Connect(function(who)
							if who == player and role == "doctor" and i == myClinic then
								Sfx.play("tap", 0.6)
								startExam(b)
							end
						end)
					end
					local waiting = (m:GetAttribute("Customer") or 0) ~= 0 and not m:GetAttribute("Treating")
					local playerWaiting = b == 1 and occupantWaiting()
					-- 2층 침대에 누운 플레이어 (혼자 체험으로 넘어가기 전)
					if Config.isUpstairs(b) and (m:GetAttribute("Player") or 0) ~= 0 then
						playerWaiting = not m:GetAttribute("DemoTreating") and not m:GetAttribute("DemoSelf")
						-- 미용침: 환자가 부위를 고른 뒤부터
						if Config.BedTech[b] == "needle" and (m:GetAttribute("NeedleArea") or "") == "" then
							playerWaiting = false
						end
					end
					call.Enabled = mine and state == "clinic" and (waiting or playerWaiting)
					-- 2층: 환자 플레이어는 빈 침대에 누워 직접 체험
					local lie = m:FindFirstChild("LiePrompt")
					if lie then
						lie.Enabled = role == "patient"
							and PatientMode.canDemo()
							and (m:GetAttribute("Player") or 0) == 0
							and (m:GetAttribute("Customer") or 0) == 0
					end
					call.ActionText = playerWaiting and "다친 환자 진찰"
						or (Config.BedTech[b] and (Config.Techniques[Config.BedTech[b]].name .. " 시술") or "손님 진찰")
					if playerWaiting and Config.BedTech[b] then
						call.ActionText = "플레이어 " .. Config.Techniques[Config.BedTech[b]].name .. " 시술"
						local area = Config.NeedleAreas[m:GetAttribute("NeedleArea") or ""]
						if Config.BedTech[b] == "needle" and area then
							call.ActionText = "플레이어 침 시술 · " .. area.name
						end
					end
				end
			end
		end
		task.wait(0.25)
	end
end)

-- 지갑/계급 표시
local function updateWallet()
	local money = player:GetAttribute("Money") or 0
	local gems = player:GetAttribute("Gems") or 0
	if role == "doctor" then
		local xp = player:GetAttribute("XP") or 0
		local r, rk = Config.rankOf(xp)
		local nextRk = Config.Ranks[r + 1]
		local xpText = nextRk and (" · XP " .. xp .. "/" .. nextRk.xp) or " · XP " .. xp
		if Config.TYCOON then
			Hud.setWallet("🎓 " .. rk.name .. xpText .. "   💰 " .. money .. "   💎 " .. gems)
		else
			Hud.setWallet("🎓 " .. rk.name .. xpText)
		end
	elseif role == "patient" and Config.TYCOON then
		local ins = Config.InsuranceById[player:GetAttribute("Ins") or "none"] or Config.Insurance[1]
		local sus = math.floor(player:GetAttribute("Suspicion") or 0)
		Hud.setWallet("💰 " .. money .. "   🛡 " .. ins.name .. (sus > 0 and ("   의심도 " .. sus .. "%") or ""))
	else
		Hud.setWallet(nil)
	end
end
for _, a in ipairs({ "Money", "Gems", "XP", "Ins", "Suspicion" }) do
	player:GetAttributeChangedSignal(a):Connect(updateWallet)
end

-- 서버 알림
task.spawn(function()
	remote("Notify").OnClientEvent:Connect(function(kind, a, b, c, d, e)
		if role == "patient" then
			PatientMode.onNotify(kind, a, b, c, d, e)
			return
		end
		if role ~= "doctor" then
			return
		end
		local mid = workspace.CurrentCamera.ViewportSize / 2
		if kind == "PatientWaiting" then
			local h = Config.HazardById[b]
			Sfx.play("chime", 0.7)
			Hud.popText("🚑 다친 환자 도착 " .. (h and h.icon or ""), mid + Vector2.new(0, -120), Color3.fromRGB(255, 226, 150), 30)
			if state == "clinic" then
				Hud.setHint(
					tostring(a)
						.. " 님 부상"
						.. (h and (" (" .. h.name .. ")") or "")
						.. " · "
						.. Config.SELF_TREAT_WAIT
						.. "초 안에 침대 옆에서 [E]"
				)
			end
		elseif kind == "PatientLeft" then
			if state == "clinic" then
				enterClinic()
			elseif treatingPlayer then
				Hud.setHint(tostring(a))
			end
		elseif kind == "DemoWaiting" then
			local tech = Config.Techniques[Config.BedTech[a] or ""]
			local area = Config.NeedleAreas[c or ""]
			if area then
				tech = { name = "침 · " .. area.name }
			end
			Sfx.play("chime", 0.7)
			Hud.popText("🛏 2층 " .. (tech and tech.name or "") .. " 침대 · " .. tostring(b), mid + Vector2.new(0, -120), Color3.fromRGB(255, 210, 230), 28)
			if state == "clinic" then
				Hud.setHint(tostring(b) .. " 님 2층 " .. (tech and tech.name or "") .. " 대기 · " .. Config.SELF_TREAT_WAIT .. "초 안에 침대 옆에서 [E]")
			end
		elseif kind == "CustomerArrived" then
			local p = Config.patientData(b)
			Sfx.play("tap", 0.8, 1.3)
			local where = Config.BedTech[a] and ("2층 " .. Config.Techniques[Config.BedTech[a]].name) or (p and p.part or "")
			Hud.popText("🔔 손님 도착 · " .. where, mid + Vector2.new(0, -120), Color3.fromRGB(255, 226, 150), 28)
			if state == "clinic" then
				enterClinic()
			end
		elseif kind == "CustomerLeft" then
			Sfx.play("hurt", 0.5, 0.8)
			Hud.popText("💢 손님이 화나서 감", mid + Vector2.new(0, -120), Color3.fromRGB(255, 120, 100), 30)
			if state == "clinic" then
				enterClinic()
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
	L = Config.bedLayout(index, 1)
	PatientCtl.setLayout(L)
	CamCtl.setDefaultMode(Enum.CameraMode.LockFirstPerson)
	Collection.setRole("doctor")
	updateWallet()
	-- 표지판 OPEN/CLOSE 바꾸면 안내도 바로 바꿈
	clinicFolder:GetAttributeChangedSignal("Open"):Connect(function()
		Sfx.play("tap", 0.6)
		if state == "clinic" then
			enterClinic()
		end
	end)
	Hud.fade(1, 0.01)
	-- 내 한의원 입구 바로 앞에서 시작
	local char = character()
	char:PivotTo(CFrame.lookAt(L.spawn + Vector3.new(0, 3, -10), L.spawn + Vector3.new(0, 3, -30)))
	enterClinic()
	Hud.fade(0, 0.6)
	task.spawn(Tutorial.start, "doctor", { clinic = clinicFolder })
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
			updateWallet()
			Hud.fade(0, 0.6)
			task.spawn(Tutorial.start, "patient")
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

