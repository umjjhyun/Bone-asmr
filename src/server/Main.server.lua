-- 서버 시작점: 맵/환자 템플릿 생성, 캐릭터 스폰, 기록 저장

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

-- 맵이 만들어지기 전에 캐릭터가 떨어지지 않도록 직접 스폰
Players.CharacterAutoLoads = false

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local PatientFactory = require(script.Parent:WaitForChild("PatientFactory"))
local Hazards = require(script.Parent:WaitForChild("Hazards"))

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local dayFinished = Instance.new("RemoteEvent")
dayFinished.Name = "DayFinished"
dayFinished.Parent = remotes
-- 뼈소리 도감
local getCollection = Instance.new("RemoteFunction")
getCollection.Name = "GetCollection"
getCollection.Parent = remotes
local collect = Instance.new("RemoteEvent")
collect.Name = "Collect"
collect.Parent = remotes
-- 멀티플레이: 역할, 침대, 치료 중계
local function remote(className, name)
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end
local chooseRole = remote("RemoteFunction", "ChooseRole")
local requestBed = remote("RemoteEvent", "RequestBed")
local startTreat = remote("RemoteFunction", "StartTreat")
local doctorBusy = remote("RemoteEvent", "DoctorBusy")
local treatFx = remote("RemoteEvent", "TreatFx")
local treatDone = remote("RemoteEvent", "TreatDone")
local notify = remote("RemoteEvent", "Notify") -- 서버 → 클라이언트 알림 (종류, ...)
remotes.Parent = ReplicatedStorage

local clinicFolders = MapBuilder.build()
Hazards.build(MapBuilder)
PatientFactory.build()

----------------------------------------------------------------
-- 기록 (치료한 환자 수, 최고 별점). 스튜디오에서 API 접근이 꺼져 있으면 저장만 건너뜀
----------------------------------------------------------------
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("BoneASMR_v1")
end)

local function load(player)
	local data = { cured = 0, bestStars = 0, collection = {}, hazards = {}, pbook = {} }
	if store then
		local ok, saved = pcall(function()
			return store:GetAsync("p_" .. player.UserId)
		end)
		if ok and type(saved) == "table" then
			data.cured = tonumber(saved.cured) or 0
			data.bestStars = tonumber(saved.bestStars) or 0
			-- 도감: { [환자 id] = { [소리 key] = true } }
			if type(saved.collection) == "table" then
				for pid, sounds in pairs(saved.collection) do
					if (Config.PatientById[pid] or Config.hazardPatient(pid)) and type(sounds) == "table" then
						data.collection[pid] = {}
						for key, v in pairs(sounds) do
							if v == true and Config.BoneSoundByKey[key] then
								data.collection[pid][key] = true
							end
						end
					end
				end
			end
			-- 환자 도감: 찾은 위험 + 내 몸에서 난 뼈소리
			if type(saved.hazards) == "table" then
				for hid, v in pairs(saved.hazards) do
					if v == true and Config.HazardById[hid] then
						data.hazards[hid] = true
					end
				end
			end
			if type(saved.pbook) == "table" then
				for hid, sounds in pairs(saved.pbook) do
					if Config.HazardById[hid] and type(sounds) == "table" then
						data.pbook[hid] = {}
						for key, v in pairs(sounds) do
							if v == true and Config.BoneSoundByKey[key] then
								data.pbook[hid][key] = true
							end
						end
					end
				end
			end
		end
	end
	return data
end

local function save(player, data)
	if not store then
		return
	end
	pcall(function()
		store:SetAsync("p_" .. player.UserId, data)
	end)
end

local playerData = {}
local onCharacter -- 아래 멀티플레이 부분에서 정의

local function onPlayerAdded(player)
	local data = load(player)
	playerData[player] = data

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local cured = Instance.new("IntValue")
	cured.Name = "치료"
	cured.Value = data.cured
	cured.Parent = stats
	local best = Instance.new("IntValue")
	best.Name = "최고별"
	best.Value = data.bestStars
	best.Parent = stats
	stats.Parent = player

	-- 자동 스폰을 껐으므로 죽으면 직접 다시 스폰
	player.CharacterAdded:Connect(function(character)
		if onCharacter then
			task.spawn(onCharacter, player, character)
		end
		local humanoid = character:WaitForChild("Humanoid")
		humanoid.Died:Connect(function()
			task.delay(3, function()
				if player.Parent and player.Character == character then
					player:LoadCharacter()
				end
			end)
		end)
	end)
	player:LoadCharacter()
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	local data = playerData[player]
	if data then
		save(player, data)
	end
	playerData[player] = nil
end)

-- 클라이언트가 하루 진료(환자 5명)를 끝냈을 때
local lastReport = {}
dayFinished.OnServerEvent:Connect(function(player, stars, curedCount)
	-- 간단한 검증: 값 범위와 너무 잦은 호출 막기
	if type(stars) ~= "number" or type(curedCount) ~= "number" then
		return
	end
	local now = os.clock()
	if lastReport[player] and now - lastReport[player] < 20 then
		return
	end
	lastReport[player] = now
	stars = math.clamp(math.floor(stars), 1, 3)
	curedCount = math.clamp(math.floor(curedCount), 0, 5)

	local data = playerData[player]
	if not data then
		return
	end
	data.cured = data.cured + curedCount
	data.bestStars = math.max(data.bestStars, stars)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls["치료"].Value = data.cured
		ls["최고별"].Value = data.bestStars
	end
	save(player, data)
end)

----------------------------------------------------------------
-- 뼈소리 도감
----------------------------------------------------------------
getCollection.OnServerInvoke = function(player)
	local data = playerData[player]
	-- 기록을 불러오는 중일 수 있으니 잠깐 기다림
	local waited = 0
	while not data and waited < 10 do
		waited = waited + task.wait(0.2)
		data = playerData[player]
	end
	if not data then
		return {}
	end
	return { doctor = data.collection, found = data.hazards, pbook = data.pbook }
end

local lastSave = {}
collect.OnServerEvent:Connect(function(player, patientId, keys)
	local data = playerData[player]
	local patient = type(patientId) == "string" and (Config.PatientById[patientId] or Config.hazardPatient(patientId))
	if not data or not patient or type(keys) ~= "table" or #keys > 20 then
		return
	end
	-- 그 환자에게서 나올 수 있는 소리만 인정
	local allowed = {}
	for _, s in ipairs(Config.soundsForPatient(patient)) do
		allowed[s.key] = true
	end
	data.collection[patientId] = data.collection[patientId] or {}
	for _, key in ipairs(keys) do
		if type(key) == "string" and allowed[key] then
			data.collection[patientId][key] = true
		end
	end
	-- 너무 자주 저장하지 않게 (나갈 때도 저장됨)
	local now = os.clock()
	if not lastSave[player] or now - lastSave[player] > 10 then
		lastSave[player] = now
		task.spawn(save, player, data)
	end
end)

----------------------------------------------------------------
-- 멀티플레이: 의사(최대 3명, 한의원 1곳씩) / 환자(나머지)
----------------------------------------------------------------
local clinics = {}
for i, folder in ipairs(clinicFolders) do
	local mattress = folder.Interior.TreatmentBed.Mattress
	clinics[i] = {
		index = i,
		folder = folder,
		layout = Config.clinicLayout(i),
		doctor = nil, -- 의사 플레이어
		occupant = nil, -- 침대에 누운 환자 플레이어
		treater = nil, -- 지금 치료 중인 사람 (의사 또는 혼자 치료하는 환자 본인)
		keys = {}, -- 이번 치료에서 난 뼈소리
		token = 0,
	}
	folder:SetAttribute("Doctor", "")
	folder:SetAttribute("DoctorId", 0)
	folder:SetAttribute("Occupant", 0)
	folder:SetAttribute("Busy", false)
	folder:SetAttribute("Treating", false)
	mattress:SetAttribute("Clinic", i)
end

local injuries = {} -- [player] = { hazard, motor, c0, immuneUntil }
local immune = {} -- [player] = os.clock() 까지 다치지 않음

local function getData(player)
	return playerData[player]
end

local function setBoard(c)
	local name = c.doctor and c.doctor.DisplayName or nil
	c.folder:SetAttribute("Doctor", name or "")
	c.folder:SetAttribute("DoctorId", c.doctor and c.doctor.UserId or 0)
	local board = c.folder:FindFirstChild("DoctorBoard", true)
	local label = board and board:FindFirstChild("DoctorName", true)
	if label then
		label.Text = name and ("원장 " .. name) or "원장님 (NPC)"
	end
end

local function findMotor(char, j)
	local part = char:FindFirstChild(j.part)
	if part then
		for _, c in ipairs(part:GetChildren()) do
			if c:IsA("Motor6D") and c.Name == j.motor then
				return c
			end
		end
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and d.Name == j.motor then
			return d
		end
	end
	return nil
end

local function humanoidOf(player)
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid"), char
end

-- 다침: 관절을 비틀고, 느리게 걷고, 도감에 기록
local function injure(player, hazardId)
	local h = Config.HazardById[hazardId]
	local hum, char = humanoidOf(player)
	if not h or not hum or injuries[player] then
		return
	end
	local j = Config.Joints[h.joint]
	local motor = findMotor(char, j)
	local info = { hazard = hazardId, motor = motor }
	if motor then
		info.c0 = motor.C0
		pcall(function()
			motor:SetAttribute("OrigC0", info.c0)
			motor.C0 = info.c0 * Config.twist(j.axis, Config.TH0)
		end)
	end
	injuries[player] = info
	hum.WalkSpeed = 8
	pcall(function()
		hum.UseJumpPower = false
		hum.JumpHeight = 2
	end)
	player:SetAttribute("Injury", hazardId)

	-- 다친 순간의 뼈소리 하나
	local pool = Config.soundsForPatient(h)
	local bone = pool[math.random(1, #pool)]
	local data = getData(player)
	local first = false
	if data then
		first = not data.hazards[hazardId]
		data.hazards[hazardId] = true
		data.pbook[hazardId] = data.pbook[hazardId] or {}
		data.pbook[hazardId][bone.key] = true
	end
	notify:FireClient(player, "Injured", hazardId, bone.key, first)
end

-- 낫게 하기: 관절/속도 원래대로
local function heal(player)
	local info = injuries[player]
	injuries[player] = nil
	player:SetAttribute("Injury", nil)
	immune[player] = os.clock() + 4
	if info and info.motor and info.motor.Parent and info.c0 then
		pcall(function()
			info.motor.C0 = info.c0
			info.motor:SetAttribute("OrigC0", nil)
		end)
	end
	local hum = humanoidOf(player)
	if hum then
		hum.WalkSpeed = 16
		pcall(function()
			hum.JumpHeight = 7.2
		end)
	end
end

local function clinicOfDoctor(player)
	for _, c in ipairs(clinics) do
		if c.doctor == player then
			return c
		end
	end
	return nil
end

local function clinicOfOccupant(player)
	for _, c in ipairs(clinics) do
		if c.occupant == player then
			return c
		end
	end
	return nil
end

local function standUp(player, c)
	local hum, char = humanoidOf(player)
	if char then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = false
		end
		if hum then
			hum.PlatformStand = false
		end
		local p = c.layout.spawn + Vector3.new(0, 3, -6)
		char:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, 10)))
	end
end

-- 침대 비우기 (치료 끝/나감/죽음)
local function clearBed(c)
	c.occupant = nil
	c.treater = nil
	c.keys = {}
	c.token = c.token + 1
	c.folder:SetAttribute("Occupant", 0)
	c.folder:SetAttribute("Treating", false)
end

-- 의사가 없거나 늦으면 환자가 직접 교정 (원장님 NPC 가 안내)
local function beginSelfTreat(c)
	if not c.occupant or c.treater then
		return
	end
	c.treater = c.occupant
	c.folder:SetAttribute("Treating", true)
	notify:FireClient(c.occupant, "SelfTreat", c.index)
	if c.doctor then
		notify:FireClient(c.doctor, "PatientLeft", "환자가 혼자 고치기 시작했어요")
	end
end

local function layOnBed(player, c)
	local hum, char = humanoidOf(player)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not hum then
		return false
	end
	c.occupant = player
	c.treater = nil
	c.keys = {}
	c.token = c.token + 1
	c.folder:SetAttribute("Occupant", player.UserId)
	root.Anchored = true
	hum.PlatformStand = true
	char:PivotTo(Config.lyingCFrame(c.layout))
	local hasDoctor = c.doctor ~= nil
	notify:FireClient(player, "OnBed", c.index, hasDoctor and c.doctor.DisplayName or nil, Config.SELF_TREAT_WAIT)
	local my = c.token
	if hasDoctor then
		notify:FireClient(c.doctor, "PatientWaiting", player.DisplayName, injuries[player].hazard)
		task.delay(Config.SELF_TREAT_WAIT, function()
			if c.token == my then
				beginSelfTreat(c)
			end
		end)
	else
		task.delay(2.5, function()
			if c.token == my then
				beginSelfTreat(c)
			end
		end)
	end
	return true
end

-- 다친 환자가 치료를 끝내고 일어남
local function finishTreat(c, byDoctor)
	local patient = c.occupant
	if not patient then
		return
	end
	local info = injuries[patient]
	local hid = info and info.hazard
	local keys = {}
	for k in pairs(c.keys) do
		table.insert(keys, k)
	end
	heal(patient)
	standUp(patient, c)
	local doctorName = byDoctor and c.doctor and c.doctor.DisplayName or nil
	clearBed(c)
	notify:FireClient(patient, "Healed", hid, keys, doctorName)
	local data = getData(patient)
	if data then
		task.spawn(save, patient, data)
	end
	if byDoctor and c.doctor then
		local dd = getData(c.doctor)
		if dd then
			dd.cured = dd.cured + 1
			local ls = c.doctor:FindFirstChild("leaderstats")
			if ls then
				ls["치료"].Value = dd.cured
			end
		end
	end
end

-- 의사 자리 내놓기
local function releaseDoctor(player)
	local c = clinicOfDoctor(player)
	if not c then
		return
	end
	c.doctor = nil
	c.folder:SetAttribute("Busy", false)
	setBoard(c)
	if c.occupant then
		if c.treater == player then
			c.treater = nil
			c.folder:SetAttribute("Treating", false)
		end
		beginSelfTreat(c)
	end
end

-- 침대에서 내려오기 (치료 전에 나가거나 죽었을 때)
local function leaveBed(player)
	local c = clinicOfOccupant(player)
	if not c then
		return
	end
	local doctor = c.doctor
	local wasDoctorTreating = c.treater ~= nil and c.treater == doctor
	clearBed(c)
	if doctor and wasDoctorTreating then
		notify:FireClient(doctor, "PatientLeft", "환자가 가 버렸어요")
	end
end

chooseRole.OnServerInvoke = function(player, role)
	if role == "doctor" then
		local mine = clinicOfDoctor(player)
		if mine then
			return true, mine.index
		end
		for _, c in ipairs(clinics) do
			if not c.doctor then
				-- 환자였다면 정리
				leaveBed(player)
				if injuries[player] then
					heal(player)
				end
				c.doctor = player
				setBoard(c)
				player:SetAttribute("Role", "doctor")
				player:SetAttribute("Clinic", c.index)
				return true, c.index
			end
		end
		return false, "의사 자리가 다 찼어요 (" .. Config.MAX_DOCTORS .. "/" .. Config.MAX_DOCTORS .. ")"
	elseif role == "patient" then
		releaseDoctor(player)
		player:SetAttribute("Role", "patient")
		player:SetAttribute("Clinic", nil)
		return true, 0
	end
	return false, "알 수 없는 역할"
end

-- 위험요소: 환자만, 안 다친 상태, 침대 밖, 잠깐의 무적 시간 뒤
Hazards.start(function(player)
	if player:GetAttribute("Role") ~= "patient" or injuries[player] or clinicOfOccupant(player) then
		return false
	end
	if immune[player] and os.clock() < immune[player] then
		return false
	end
	local hum = humanoidOf(player)
	return hum ~= nil and hum.Health > 0
end, injure)

requestBed.OnServerEvent:Connect(function(player, index)
	local c = type(index) == "number" and clinics[index]
	if not c or not injuries[player] or c.occupant or clinicOfOccupant(player) then
		return
	end
	if c.folder:GetAttribute("Busy") then
		return
	end
	local _, char = humanoidOf(player)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	-- 침대 가까이에 있어야 함
	if not root or (root.Position - c.layout.bedCenter).Magnitude > 16 then
		return
	end
	layOnBed(player, c)
end)

-- 의사가 침대의 [E] → 누운 환자 치료 시작
startTreat.OnServerInvoke = function(player)
	local c = clinicOfDoctor(player)
	if not c or not c.occupant or c.treater then
		return nil
	end
	local info = injuries[c.occupant]
	if not info then
		return nil
	end
	c.treater = player
	c.folder:SetAttribute("Treating", true)
	notify:FireClient(c.occupant, "DoctorStarted", player.DisplayName)
	return { userId = c.occupant.UserId, hazard = info.hazard, name = c.occupant.DisplayName }
end

doctorBusy.OnServerEvent:Connect(function(player, busy)
	local c = clinicOfDoctor(player)
	if c then
		c.folder:SetAttribute("Busy", busy == true)
	end
end)

local VALID_Q = { perfect = true, soft = true, weak = true, hurt = true, miss = true }
local fxCount = {}
-- 교정 한 번 할 때마다: 누운 환자에게 소리/화면 효과 전달 + 환자 도감 기록
treatFx.OnServerEvent:Connect(function(player, q, key, theta)
	if type(q) ~= "string" or not VALID_Q[q] then
		return
	end
	local c = nil
	for _, cc in ipairs(clinics) do
		if cc.treater == player and cc.occupant then
			c = cc
		end
	end
	if not c then
		return
	end
	-- 너무 잦은 호출 막기
	local now = os.clock()
	local fc = fxCount[player]
	if not fc or now - fc.t > 1 then
		fc = { t = now, n = 0 }
		fxCount[player] = fc
	end
	fc.n = fc.n + 1
	if fc.n > 12 then
		return
	end
	local info = injuries[c.occupant]
	local h = info and Config.HazardById[info.hazard]
	if not h then
		return
	end
	local validKey = nil
	if q == "perfect" and type(key) == "string" then
		for _, s in ipairs(Config.soundsForPatient(h)) do
			if s.key == key then
				validKey = key
			end
		end
	end
	if validKey then
		c.keys[validKey] = true
		local data = getData(c.occupant)
		if data then
			data.pbook[h.id] = data.pbook[h.id] or {}
			data.pbook[h.id][validKey] = true
		end
	end
	theta = type(theta) == "number" and math.clamp(theta, 0, 60) or 0
	if c.occupant ~= player then
		notify:FireClient(c.occupant, "TreatFx", q, validKey, theta)
	end
end)

treatDone.OnServerEvent:Connect(function(player)
	for _, c in ipairs(clinics) do
		if c.treater == player and c.occupant then
			finishTreat(c, c.occupant ~= player)
			return
		end
	end
end)

-- 다시 태어나면 역할에 맞는 곳에서 시작, 다친 상태는 풀림
onCharacter = function(player, character)
	leaveBed(player)
	injuries[player] = nil
	player:SetAttribute("Injury", nil)
	character:WaitForChild("HumanoidRootPart", 10)
	local c = clinicOfDoctor(player)
	if c then
		local p = c.layout.spawn + Vector3.new(0, 3, -10)
		character:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, -20)))
	end
end

Players.PlayerRemoving:Connect(function(player)
	releaseDoctor(player)
	leaveBed(player)
	injuries[player] = nil
	immune[player] = nil
	fxCount[player] = nil
end)
