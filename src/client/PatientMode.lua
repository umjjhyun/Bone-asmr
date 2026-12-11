-- 환자 플레이어 모드
-- 마을을 돌아다니며 숨은 위험을 찾아 다침 → 아무 한의원 침대에 누움 →
-- 의사 플레이어가 치료(뼈소리가 내 귀에도 들림) 또는 의사가 없으면 직접 교정 → 낫고 도감에 기록

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local CamCtl = require(script.Parent:WaitForChild("CamCtl"))
local PatientCtl = require(script.Parent:WaitForChild("PatientCtl"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Collection = require(script.Parent:WaitForChild("Collection"))
local Voice = require(script.Parent:WaitForChild("Voice"))
local InjuryPose = require(script.Parent:WaitForChild("InjuryPose"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local UserInputService = game:GetService("UserInputService")

local PatientMode = {}

local player = Players.LocalPlayer
local deps = nil -- { setControls, fixMethods }
local active = false
local state = "town" -- town | bed | self | healed
local hazardId = nil
local clinicIndex = nil
local me = nil -- 내 캐릭터를 환자처럼 다루는 PatientCtl
local stats = nil

local RED = Color3.fromRGB(255, 110, 96)

----------------------------------------------------------------
-- 「어흐~」 버튼 (침대에 누워 있을 때만, 키보드 V)
----------------------------------------------------------------
local voiceButton = nil
local function showVoice(on)
	if on and not voiceButton then
		voiceButton = Instance.new("TextButton")
		voiceButton.Name = "VoiceButton"
		voiceButton.AnchorPoint = Vector2.new(1, 0.5)
		voiceButton.Position = UDim2.new(1, -24, 0.62, 0)
		voiceButton.Size = UDim2.fromOffset(104, 104)
		voiceButton.BackgroundColor3 = Color3.fromRGB(255, 236, 200)
		voiceButton.Text = "😌\n어흐~"
		voiceButton.Font = Enum.Font.GothamBold
		voiceButton.TextSize = 24
		voiceButton.TextColor3 = Color3.fromRGB(120, 70, 40)
		voiceButton.ZIndex = 20
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = voiceButton
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(200, 130, 80)
		st.Thickness = 4
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = voiceButton
		local key = Instance.new("TextLabel")
		key.AnchorPoint = Vector2.new(0.5, 0)
		key.Position = UDim2.new(0.5, 0, 1, 4)
		key.Size = UDim2.fromOffset(60, 18)
		key.BackgroundTransparency = 1
		key.Text = "[V]"
		key.Font = Enum.Font.GothamBold
		key.TextSize = 14
		key.TextColor3 = Color3.new(1, 1, 1)
		key.TextStrokeTransparency = 0.4
		key.Visible = UserInputService.KeyboardEnabled
		key.Parent = voiceButton
		-- 쿨타임: 버튼 위 어둡게 + 남은 초
		local cool = Instance.new("TextLabel")
		cool.Name = "Cooldown"
		cool.Size = UDim2.fromScale(1, 1)
		cool.BackgroundColor3 = Color3.fromRGB(40, 30, 26)
		cool.BackgroundTransparency = 0.35
		cool.Font = Enum.Font.GothamBold
		cool.TextSize = 34
		cool.TextColor3 = Color3.new(1, 1, 1)
		cool.ZIndex = 21
		cool.Visible = false
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(1, 0)
		cc.Parent = cool
		cool.Parent = voiceButton
		voiceButton.Parent = Hud.gui()
		local function showCool()
			task.spawn(function()
				while voiceButton and voiceButton.Parent do
					local left = Voice.cooldownLeft()
					if left <= 0 then
						break
					end
					cool.Visible = true
					cool.Text = tostring(math.ceil(left))
					task.wait(0.1)
				end
				cool.Visible = false
			end)
		end
		local function say()
			if Voice.say() then
				Tutorial.mark("voice")
				showCool()
				voiceButton.Size = UDim2.fromOffset(92, 92)
				task.delay(0.12, function()
					voiceButton.Size = UDim2.fromOffset(104, 104)
				end)
			end
		end
		voiceButton.Activated:Connect(say)
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and input.KeyCode == Enum.KeyCode.V and voiceButton.Visible then
				say()
			end
		end)
	end
	if voiceButton then
		voiceButton.Visible = on
	end
end

local function remotes()
	return ReplicatedStorage:WaitForChild("Remotes")
end

local function center()
	local cam = workspace.CurrentCamera
	return cam.ViewportSize / 2
end

local function painScreen()
	if not me then
		return center()
	end
	local p = workspace.CurrentCamera:WorldToViewportPoint(me:painPosition())
	return Vector2.new(p.X, p.Y - 90)
end

local function countFound()
	return Collection.foundCount()
end

local function townHud()
	Hud.hideBubble()
	Hud.hideFixButton()
	Hud.setChip("PATIENT · 환자", Color3.fromRGB(170, 90, 60))
	Hud.setQueue("발견한 위험 " .. countFound() .. " / " .. #Config.Hazards)
	if hazardId then
		local h = Config.HazardById[hazardId]
		local j = Config.Joints[h.joint]
		Hud.setHint(h.icon .. " " .. h.how .. "\n" .. string.match(j.name, "^%S+") .. " 뼈 틀어짐 · 한의원 침대에서 [E] 치료 받기")
		Hud.setStatus("🦴 " .. j.name .. " 틀어짐 " .. Config.TH0 .. "°", Color3.fromRGB(255, 190, 150))
	else
		Hud.setHint(
			"숨은 위험 찾기 · 인도, 차도, 공원, 골목, 한의원 앞마당"
				.. (Config.TYCOON and "\n보험사(공원 오른쪽)에서 보험 가입 → 치료 끝날 때마다 보험금" or "")
		)
		Hud.setStatus(nil)
	end
end

local function setAnimations(on)
	local char = player.Character
	if not char then
		return
	end
	local animate = char:FindFirstChild("Animate")
	if animate then
		animate.Disabled = not on
	end
	if not on then
		local hum = char:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
				t:Stop(0.1)
			end
		end
	end
end

function PatientMode.init(d)
	deps = d
end

function PatientMode.isActive()
	return active
end

-- 2층 시술실 침대에 누워 볼 수 있나 (마을에 있고 다친 상태가 아닐 때도 됨)
function PatientMode.canDemo()
	return active and state == "town"
end

function PatientMode.isInjured()
	return hazardId ~= nil and state == "town"
end

function PatientMode.start()
	active = true
	state = "town"
	hazardId = player:GetAttribute("Injury")
	CamCtl.setDefaultMode(Enum.CameraMode.Classic)
	CamCtl.exit()
	Collection.setRole("patient")
	Collection.setEnabled(true)
	deps.setControls(true)
	local char = player.Character
	if char then
		local p = Config.TownSpawn
		char:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, -10)))
	end
	townHud()
end

----------------------------------------------------------------
-- 다침
----------------------------------------------------------------
local function onInjured(hid, key, first)
	local h = Config.HazardById[hid]
	if not h then
		return
	end
	hazardId = hid
	local bone = Config.BoneSoundByKey[key]
	Sfx.play("hurt", 0.9)
	if bone then
		Sfx.play(bone.id, 1, 0.95 + math.random() * 0.1)
	end
	Hud.flash(0.5, Color3.fromRGB(255, 60, 50))
	Hud.popText(h.icon .. " " .. h.name .. "!", center() + Vector2.new(0, -80), RED, 40)
	if bone then
		Hud.popText(Config.BoneKindName[bone.kind] .. "!", center() + Vector2.new(0, -30), Color3.new(1, 1, 1), 34)
	end
	local fresh, isNew = Collection.addPatient(hid, { key })
	if isNew or first then
		task.delay(0.5, function()
			Hud.popText("📖 환자 도감 추가", center() + Vector2.new(0, 20), Color3.fromRGB(255, 226, 150), 26)
		end)
		if first and Config.TYCOON then
			task.delay(1.1, function()
				Hud.popText("💰 +" .. Config.FIRST_HAZARD_BONUS .. " 첫 발견", center() + Vector2.new(0, 60), Color3.fromRGB(255, 226, 150), 24)
			end)
		end
		Collection.bounce()
	elseif fresh > 0 then
		Collection.bounce()
	end
	-- 넘어지는 연출 (내 캐릭터는 내가 움직임)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root then
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.FallingDown)
		end)
		root.AssemblyLinearVelocity = -root.CFrame.LookVector * 18 + Vector3.new(0, 16, 0)
	end
	townHud()
end

----------------------------------------------------------------
-- 침대
----------------------------------------------------------------
local function bedCamera(i)
	local L = Config.clinicLayout(i)
	local c = L.bedCenter
	CamCtl.enter(CFrame.lookAt(c + Vector3.new(-1, 11, 7), c + Vector3.new(0.5, 2, 0)), 55)
end

local function makeMe()
	local char = player.Character
	local data = Config.injuryPatientData(hazardId, player.DisplayName)
	if not char or not data then
		return nil
	end
	local p = PatientCtl.fromCharacter(char, data)
	p:setTheta(Config.TH0)
	p.shownTheta = Config.TH0
	return p
end

local function setThetaStatus(theta)
	local align = math.floor((1 - theta / (Config.TH0 * 1.2)) * 100 + 0.5)
	align = math.max(0, math.min(100, align))
	Hud.setStatus(
		string.format("뼈 틀어짐 %.1f°  ·  정렬 %d%%", theta, align),
		theta < 6 and Color3.fromRGB(120, 240, 150) or Color3.fromRGB(255, 210, 150)
	)
end

local waitToken = 0
local function onBed(i, doctorName, waitSec)
	if not hazardId then
		return
	end
	state = "bed"
	clinicIndex = i
	showVoice(true)
	deps.setControls(false)
	Collection.setEnabled(false)
	setAnimations(false)
	bedCamera(i)
	me = makeMe()
	local h = Config.HazardById[hazardId]
	Hud.setChip("치료 대기 · " .. i .. "호점", Color3.fromRGB(46, 110, 86))
	local L = Config.clinicLayout(i)
	Hud.setBubbleAnchor(function()
		return L.bedCenter + Vector3.new(-3, 6, 0)
	end)
	Hud.showBubble(player.DisplayName, h.ko, h.en)
	if doctorName then
		waitToken = waitToken + 1
		local my = waitToken
		task.spawn(function()
			local left = waitSec or Config.SELF_TREAT_WAIT
			while left > 0 and state == "bed" and my == waitToken do
				Hud.setHint(doctorName .. " 선생님 대기 중 · " .. left .. "초 뒤 혼자 교정")
				task.wait(1)
				left = left - 1
			end
		end)
	else
		Hud.setHint("의사 없음 · 곧 혼자 교정 시작")
	end
	if me then
		setThetaStatus(me.theta)
	end
end

local function onDoctorStarted(name)
	waitToken = waitToken + 1
	Hud.hideBubble()
	Hud.setChip("치료 중 · " .. name .. " 선생님", Color3.fromRGB(46, 110, 86))
	Hud.setHint(name .. " 선생님 치료 중")
	Sfx.play("chime", 0.5)
end

-- 의사가 교정할 때마다 같은 소리/효과
local function onTreatFx(q, key, theta)
	if q == "perfect" then
		local bone = key and Config.BoneSoundByKey[key]
		if bone then
			Sfx.play(bone.id, 1, 0.97 + math.random() * 0.06)
			Hud.popText(Config.BoneKindName[bone.kind] .. "!", painScreen(), Color3.new(1, 1, 1), 46)
			if hazardId then
				if Collection.addPatient(hazardId, { key }) > 0 then
					Hud.popText("새 뼈소리!", painScreen() + Vector2.new(0, 44), Color3.fromRGB(255, 226, 150), 22)
				end
			end
		else
			Sfx.crack()
		end
		CamCtl.shake(1)
		Hud.flash(0.45)
	elseif q == "soft" then
		local light = Config.BoneSounds[math.random(1, 6)]
		Sfx.play(light.id, 0.55, 1.05)
		CamCtl.shake(0.4)
		Hud.popText(Config.BoneKindName[light.kind], painScreen(), Color3.fromRGB(255, 214, 102), 30)
	elseif q == "hurt" then
		Sfx.play("hurt", 0.9)
		CamCtl.shake(0.9)
		Hud.flash(0.35, Color3.fromRGB(255, 60, 50))
		Hud.popText("아야!!", painScreen(), RED, 40)
	elseif q == "weak" then
		Sfx.play("tap", 0.3)
		Hud.popText("스윽…", painScreen(), Color3.fromRGB(207, 216, 224), 24)
	end
	if me and type(theta) == "number" then
		me:setTheta(theta)
		me.shownTheta = theta
		me:updatePose(1)
	end
	if type(theta) == "number" then
		setThetaStatus(theta)
	end
end

-- 의사가 없거나 늦어서 직접 교정
local function onSelfTreat()
	if state ~= "bed" or not hazardId then
		return
	end
	state = "self"
	waitToken = waitToken + 1
	me = me or makeMe()
	if not me then
		return
	end
	local data = me.data
	Hud.setBubbleAnchor(function()
		return Config.clinicLayout(clinicIndex).bedCenter + Vector3.new(-3, 6, 0)
	end)
	Hud.hideBubble()
	Hud.setHint("의사 없음 · 혼자 교정")
	Hud.setChip("혼자 교정 · " .. data.part, Color3.fromRGB(46, 110, 86))
	task.wait(1.6)
	if state ~= "self" then
		return
	end
	Hud.hideBubble()
	local method = deps.fixMethods[data.fix] or deps.fixMethods.hold
	Hud.setChip("혼자 교정 · " .. data.part .. " · " .. (method.title or ""), Color3.fromRGB(46, 110, 86))
	Hud.setHint(method.hint or "탭!")
	local focus = me:painPosition()
	CamCtl.moveTo(CFrame.lookAt(focus + Vector3.new(0.4, 6.5, 5), focus), 0.7)
	stats = { perfect = 0, soft = 0, hurt = 0, wrong = 0, collected = {} }
	local fx = remotes():WaitForChild("TreatFx")
	method.run({
		hud = Hud,
		cam = CamCtl,
		patient = me,
		stats = stats,
		onFx = function(q, key, theta)
			fx:FireServer(q, key, theta)
			if q == "perfect" and key and hazardId then
				Collection.addPatient(hazardId, { key })
			end
		end,
		onHurt = function() end,
		onDone = function()
			task.spawn(function()
				pcall(function()
					remotes():WaitForChild("TreatDone"):InvokeServer()
				end)
			end)
		end,
	})
end

local function onHealed(hid, keys, doctorName, claim)
	local h = hid and Config.HazardById[hid]
	state = "town"
	showVoice(false)
	hazardId = nil
	me = nil
	waitToken = waitToken + 1
	setAnimations(true)
	CamCtl.exit()
	Hud.hideBubble()
	Hud.setStatus(nil)
	Hud.setHint(nil)
	Hud.setChip("PATIENT · 환자", Color3.fromRGB(170, 90, 60))
	Collection.setEnabled(true)
	local fresh = 0
	local names = {}
	if hid then
		fresh = Collection.addPatient(hid, keys or {})
	end
	for _, key in ipairs(keys or {}) do
		local s = Config.BoneSoundByKey[key]
		if s then
			table.insert(names, Config.BoneKindName[s.kind] .. " " .. string.sub(key, -1))
		end
	end
	Sfx.play("chime", 0.7)
	Hud.card({
		kick = "치료 끝",
		text = doctorName and (doctorName .. " 선생님 치료로 완치") or "혼자 교정 완료",
		stat = (h and (h.icon .. " " .. h.name .. " · " .. Config.Joints[h.joint].name .. "\n") or "")
			.. (#names > 0 and ("모은 뼈소리: " .. table.concat(names, " · ") .. (fresh > 0 and ("  (새 소리 " .. fresh .. "개!)") or ""))
				or "완벽한 교정 때 뼈소리 수집")
			.. (not Config.TYCOON and "" or claim and (claim.denied and ("\n🛡 " .. claim.tier .. " · 보험금 거절 (의심도 100%)") or ("\n🛡 " .. claim.tier .. " · 보험금 💰 +" .. claim.amount)) or "\n🛡 무보험 · 보험사에서 가입하면 보험금")
			.. "\n도감 → 🤕 환자 도감에서 다시 듣기",
		button = "마을로",
		onClick = function()
			deps.setControls(true)
			townHud()
		end,
	})
end

----------------------------------------------------------------
-- 2층 체험: 미용침/부항/뜸 침대에 누워 내 몸에 직접 해 보기
----------------------------------------------------------------
local demo = nil -- { i, b, tech, data, method, mirror, token }

-- 미용침 침대: 침 맞을 부위 고르기 (얼굴 / 목 / 등 / 허리)
local areaPanel = nil
local function hideAreas()
	if areaPanel then
		areaPanel:Destroy()
		areaPanel = nil
	end
end

local function techLabel(tech, area)
	local a = Config.NeedleAreas[area or ""]
	if tech == "needle" and a and area ~= "face" then
		return "침 · " .. a.name
	end
	return Config.Techniques[tech].name
end

local function endDemo()
	if demo and demo.running then
		Tutorial.mark("demoEnd")
	end
	hideAreas()
	state = "town"
	me = nil
	if demo and demo.mirror then
		pcall(demo.mirror.destroy)
	end
	demo = nil
	-- 체험 중에 덮어쓴 관절 각도 풀기 (다친 상태면 원래대로 꺾임)
	InjuryPose.clearOverride(player)
	showVoice(false)
	setAnimations(true)
	CamCtl.exit()
	Hud.hideBubble()
	Hud.setStatus(nil)
	Hud.setHint(nil)
	Collection.setEnabled(true)
	pcall(function()
		remotes():WaitForChild("DemoDone"):FireServer()
	end)
end

local function demoCard(kick, text, stat)
	Sfx.play("chime", 0.6)
	Hud.card({
		kick = kick,
		text = text,
		stat = stat,
		button = "닫기",
		onClick = function()
			deps.setControls(true)
			townHud()
		end,
	})
end

-- 혼자 체험: 내 몸에 내가 시술
local function runSelf()
	if not demo or demo.running then
		return
	end
	demo.running = true
	local d = demo
	local name = d.label or Config.Techniques[d.tech].name
	Hud.setChip(name .. " 체험 · 혼자", Color3.fromRGB(150, 70, 120))
	Hud.setHint(d.method.hint or "탭!")
	stats = { perfect = 0, soft = 0, hurt = 0, wrong = 0, collected = {} }
	local ok, err = pcall(function()
		d.method.run({
			hud = Hud,
			cam = CamCtl,
			patient = me,
			stats = stats,
			onHurt = function() end,
			onDone = function()
				if demo ~= d then
					return
				end
				endDemo()
				demoCard(
					name .. " 체험 끝",
					"“" .. d.data.done .. "”",
					"완벽 " .. stats.perfect .. " · 약함 " .. stats.soft .. " · 실수 " .. stats.hurt
				)
			end,
		})
	end)
	if not ok then
		Hud.showError("체험 시작 중 오류:\n" .. tostring(err))
		endDemo()
		deps.setControls(true)
		townHud()
	end
end

-- 의사가 시술: 의사 화면에서 오는 알림대로 내 화면에도 침/컵/뜸
local function onDemoDoctor(doctorName)
	if not demo or demo.running then
		return
	end
	demo.running = true
	demo.token = (demo.token or 0) + 1
	local name = demo.label or Config.Techniques[demo.tech].name
	Hud.setChip(name .. " · " .. tostring(doctorName) .. " 선생님", Color3.fromRGB(150, 70, 120))
	Hud.setHint(tostring(doctorName) .. " 선생님 시술 중 · 오른쪽 [어흐~]")
	Sfx.play("chime", 0.5)
	if demo.method.mirror then
		local ok, m = pcall(demo.method.mirror, { hud = Hud, cam = CamCtl, patient = me })
		if ok then
			demo.mirror = m
		end
	end
end

local function onDemoHealed(doctorName)
	if not demo then
		return
	end
	local d = demo
	local name = d.label or Config.Techniques[d.tech].name
	task.wait(1)
	if demo ~= d then
		return
	end
	endDemo()
	demoCard(name .. " 끝", tostring(doctorName) .. " 선생님 시술", "“" .. d.data.done .. "”")
end

local function showAreas(i, b)
	hideAreas()
	state = "demo"
	deps.setControls(false)
	Collection.setEnabled(false)
	setAnimations(false)
	showVoice(false)
	local L = Config.bedLayout(i, b)
	CamCtl.enter(CFrame.lookAt(L.examCameraPos, L.examCameraFocus), 50)
	Hud.setChip("미용침 침대 · " .. i .. "호점 2층", Color3.fromRGB(150, 70, 120))
	Hud.setHint("침 맞을 부위 선택")
	local panel = Instance.new("Frame")
	panel.Name = "NeedleAreas"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.55)
	panel.Size = UDim2.fromOffset(4 * 112 + 3 * 12 + 32, 186)
	panel.BackgroundColor3 = Color3.fromRGB(40, 30, 38)
	panel.BackgroundTransparency = 0.15
	panel.ZIndex = 30
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 18)
	c.Parent = panel
	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(0, 12)
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundTransparency = 1
	title.Text = "침 맞을 부위"
	title.Font = Enum.Font.GothamBold
	title.TextSize = 24
	title.TextColor3 = Color3.fromRGB(255, 210, 230)
	title.ZIndex = 31
	title.Parent = panel
	for k, id in ipairs(Config.NEEDLE_AREAS) do
		local a = Config.NeedleAreas[id]
		local btn = Instance.new("TextButton")
		btn.Name = id
		btn.Position = UDim2.fromOffset(16 + (k - 1) * 124, 54)
		btn.Size = UDim2.fromOffset(112, 112)
		btn.BackgroundColor3 = Color3.fromRGB(255, 236, 244)
		btn.Text = a.icon .. "\n" .. a.name .. (a.prone and "\n엎드림" or "\n바로 누움")
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 20
		btn.TextColor3 = Color3.fromRGB(110, 50, 80)
		btn.ZIndex = 31
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 14)
		bc.Parent = btn
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(255, 150, 200)
		st.Thickness = 3
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = btn
		btn.Parent = panel
		btn.Activated:Connect(function()
			if areaPanel ~= panel then
				return
			end
			Sfx.play("tap", 0.6, 1.4)
			hideAreas()
			Hud.setHint(a.name .. " · 눕는 중")
			pcall(function()
				remotes():WaitForChild("DemoArea"):FireServer(id)
			end)
		end)
	end
	panel.Parent = Hud.gui()
	areaPanel = panel
	-- 시간 지나면 서버가 얼굴로 정함
	task.spawn(function()
		local left = Config.NEEDLE_CHOOSE_WAIT
		while left > 0 and areaPanel == panel do
			title.Text = "침 맞을 부위 · " .. left
			task.wait(1)
			left = left - 1
		end
	end)
end

local function onDemoBed(i, b, doctorName, waitSec, area)
	hideAreas()
	local tech = Config.BedTech[b]
	local data = tech and Config.demoData(tech, player.DisplayName, area)
	local char = player.Character
	local method = data and deps.fixMethods[tech]
	if not data or not char or not method then
		endDemo()
		return
	end
	state = "demo"
	Tutorial.mark("demo")
	demo = { i = i, b = b, tech = tech, data = data, method = method, label = techLabel(tech, area) }
	local d = demo
	deps.setControls(false)
	Collection.setEnabled(false)
	setAnimations(false)
	showVoice(true)
	local L = Config.bedLayout(i, b)
	CamCtl.enter(CFrame.lookAt(L.examCameraPos, L.examCameraFocus), 50)
	local name = demo.label
	Hud.setChip(name .. " 체험 · " .. i .. "호점 2층", Color3.fromRGB(150, 70, 120))
	me = PatientCtl.fromCharacter(char, data)
	me:setTheta(0)
	local head = char:FindFirstChild("Head")
	Hud.setBubbleAnchor(function()
		if head and head.Parent then
			return head.Position + Vector3.new(0, 1.5, 0)
		end
		return L.bedCenter + Vector3.new(0, 6, 0)
	end)
	if doctorName then
		-- 의사 기다리기 (시간 지나면 서버가 DemoSelf)
		task.spawn(function()
			local left = waitSec or Config.SELF_TREAT_WAIT
			while left > 0 and demo == d and not d.running do
				Hud.setHint(doctorName .. " 선생님 대기 중 · " .. left .. "초 뒤 혼자 체험 · [어흐~]")
				task.wait(1)
				left = left - 1
			end
		end)
	else
		Hud.setHint("누워서 " .. name .. " 체험 · 오른쪽 [어흐~]")
		task.wait(1.2)
		if demo == d then
			runSelf()
		end
	end
end

-- 의사 화면 → 서버 → 여기 (시술 장면)
task.spawn(function()
	remotes():WaitForChild("DemoFx").OnClientEvent:Connect(function(...)
		if demo and demo.mirror then
			pcall(demo.mirror.event, ...)
		end
	end)
end)

function PatientMode.onNotify(kind, a, b, c, d, e)
	if not active then
		return
	end
	if kind == "DemoChoose" then
		showAreas(a, b)
		return
	elseif kind == "DemoBed" then
		task.spawn(onDemoBed, a, b, c, d, e)
		return
	elseif kind == "DemoSelf" then
		-- 의사가 안 오거나 시술 중에 나감
		if demo and demo.mirror then
			pcall(demo.mirror.destroy)
			demo.mirror = nil
			demo.running = false
		end
		task.spawn(runSelf)
		return
	elseif kind == "DemoDoctor" then
		onDemoDoctor(a)
		return
	elseif kind == "DemoHealed" then
		task.spawn(onDemoHealed, a)
		return
	end
	if kind == "Injured" then
		onInjured(a, b, c)
	elseif kind == "OnBed" then
		onBed(a, b, c)
	elseif kind == "DoctorStarted" then
		onDoctorStarted(a)
	elseif kind == "TreatFx" then
		onTreatFx(a, b, c)
	elseif kind == "SelfTreat" then
		task.spawn(onSelfTreat)
	elseif kind == "Healed" then
		onHealed(a, b, c, d)
	end
end

-- 다시 태어나면 (서버가 다친 상태를 풀어 줌)
function PatientMode.onRespawn()
	if not active then
		return
	end
	state = "town"
	hazardId = nil
	me = nil
	waitToken = waitToken + 1
	hideAreas()
	if demo and demo.mirror then
		pcall(demo.mirror.destroy)
	end
	demo = nil
	InjuryPose.clearOverride(player)
	showVoice(false)
	Collection.setEnabled(true)
	task.wait(0.2)
	CamCtl.exit()
	deps.setControls(true)
	townHud()
end

return PatientMode
