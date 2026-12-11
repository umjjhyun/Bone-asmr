-- 서버 시작점: 맵/환자 템플릿 생성, 캐릭터 스폰, 기록 저장

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

-- 맵이 만들어지기 전에 캐릭터가 떨어지지 않도록 직접 스폰
Players.CharacterAutoLoads = false

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local PatientFactory = require(script.Parent:WaitForChild("PatientFactory"))
local Hazards = require(script.Parent:WaitForChild("Hazards"))

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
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
local treatDone = remote("RemoteFunction", "TreatDone")
local startCustomer = remote("RemoteFunction", "StartCustomer")
local customerDone = remote("RemoteFunction", "CustomerDone")
local shopRemote = remote("RemoteFunction", "Shop")
local notify = remote("RemoteEvent", "Notify") -- 서버 → 클라이언트 알림 (종류, ...)
local voiceRemote = remote("RemoteEvent", "Voice") -- 누운 환자의 「어흐~」 → 모두에게
local demoDone = remote("RemoteEvent", "DemoDone") -- 2층 체험 끝 (환자 플레이어 → 서버)
local startDemoTreat = remote("RemoteFunction", "StartDemoTreat") -- 의사: 2층에 누운 플레이어 시술 시작
local demoTreatDone = remote("RemoteFunction", "DemoTreatDone") -- 의사: 시술 끝
local tutorialDone = remote("RemoteFunction", "TutorialDone") -- 튜토리얼 끝/건너뜀 (역할, 건너뜀?)
local demoFx = remote("RemoteEvent", "DemoFx") -- 의사 시술 장면 → 누운 플레이어 화면
local demoArea = remote("RemoteEvent", "DemoArea") -- 미용침 침대: 환자가 고른 부위 (face/neck/back/waist)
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
	local data = {
		cured = 0,
		bestStars = 0,
		collection = {},
		hazards = {},
		pbook = {},
		money = 0,
		gems = 0,
		xp = 0,
		upg = {}, -- 큰 인테리어 { led = true, ... }
		owned = {}, -- 산 데코 { bed_gold = true }
		equip = {}, -- 장착 데코 { bed = "bed_gold" }
		ins = "none", -- 보험
		tut = {}, -- 튜토리얼 { doctor = "done" | "skip", patient = ... }
	}
	if store then
		local ok, saved = pcall(function()
			return store:GetAsync("p_" .. player.UserId)
		end)
		if ok and type(saved) == "table" then
			data.cured = tonumber(saved.cured) or 0
			data.bestStars = tonumber(saved.bestStars) or 0
			data.money = math.max(0, math.floor(tonumber(saved.money) or 0))
			data.gems = math.max(0, math.floor(tonumber(saved.gems) or 0))
			data.xp = math.max(0, math.floor(tonumber(saved.xp) or 0))
			if type(saved.upg) == "table" then
				for id, v in pairs(saved.upg) do
					if v == true and Config.UpgradeById[id] then
						data.upg[id] = true
					end
				end
			end
			if type(saved.owned) == "table" then
				for id, v in pairs(saved.owned) do
					if v == true and Config.DecorById[id] then
						data.owned[id] = true
					end
				end
			end
			if type(saved.equip) == "table" then
				for slot, id in pairs(saved.equip) do
					local d = Config.DecorById[id]
					if d and d.slot == slot and (d.gems == 0 or data.owned[id]) then
						data.equip[slot] = id
					end
				end
			end
			if type(saved.tut) == "table" then
				for _, role in ipairs({ "doctor", "patient" }) do
					local v = saved.tut[role]
					if v == "done" or v == "skip" then
						data.tut[role] = v
					end
				end
			end
			if type(saved.ins) == "string" and Config.InsuranceById[saved.ins] then
				data.ins = saved.ins
			end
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
local onDataChanged -- 의사면 한의원 모습 다시 적용 (아래에서 정의)

----------------------------------------------------------------
-- 돈 / 보석 / 경험치 (클라이언트는 player 속성으로 읽음)
----------------------------------------------------------------
local function syncAttrs(player)
	local data = playerData[player]
	if not data then
		return
	end
	player:SetAttribute("Money", data.money)
	player:SetAttribute("Gems", data.gems)
	player:SetAttribute("XP", data.xp)
	player:SetAttribute("Ins", data.ins)
	player:SetAttribute("TutDoctor", data.tut.doctor ~= nil)
	player:SetAttribute("TutPatient", data.tut.patient ~= nil)
	player:SetAttribute("Upg", HttpService:JSONEncode(data.upg))
	player:SetAttribute("Owned", HttpService:JSONEncode(data.owned))
	player:SetAttribute("Equip", HttpService:JSONEncode(data.equip))
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls["치료"].Value = data.cured
		if ls:FindFirstChild("돈") then
			ls["돈"].Value = data.money
		end
		local _, rk = Config.rankOf(data.xp)
		ls["계급"].Value = rk.name
	end
end

-- 돌려줌: 올라간 계급 이름 (없으면 nil)
local function reward(player, money, xp, gems)
	local data = playerData[player]
	if not data then
		return nil
	end
	if not Config.TYCOON then
		money, gems = 0, 0
	end
	local before = Config.rankOf(data.xp)
	data.money = data.money + (money or 0)
	data.xp = data.xp + (xp or 0)
	data.gems = data.gems + (gems or 0)
	local after, rk = Config.rankOf(data.xp)
	local up = nil
	if after > before then
		up = rk.name
		if Config.TYCOON then
			data.gems = data.gems + 10
		end
	end
	syncAttrs(player)
	return up
end

local function onPlayerAdded(player)
	local data = load(player)
	playerData[player] = data

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local cured = Instance.new("IntValue")
	cured.Name = "치료"
	cured.Value = data.cured
	cured.Parent = stats
	if Config.TYCOON then
		local money = Instance.new("IntValue")
		money.Name = "돈"
		money.Parent = stats
	end
	local rank = Instance.new("StringValue")
	rank.Name = "계급"
	rank.Parent = stats
	stats.Parent = player
	syncAttrs(player)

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
		open = false,
		beds = {
			{ mattress = mattress, cust = 0, untilT = 0, nextT = 0, treating = false },
			{ mattress = nil, cust = 0, untilT = 0, nextT = 0, treating = false },
			{ mattress = nil, cust = 0, untilT = 0, nextT = 0, treating = false }, -- 3: 미용침 (2층)
			{ mattress = nil, cust = 0, untilT = 0, nextT = 0, treating = false }, -- 4: 부항
			{ mattress = nil, cust = 0, untilT = 0, nextT = 0, treating = false }, -- 5: 뜸
		},
	}
	folder:SetAttribute("Doctor", "")
	folder:SetAttribute("DoctorId", 0)
	folder:SetAttribute("Occupant", 0)
	folder:SetAttribute("Busy", false)
	folder:SetAttribute("Treating", false)
	mattress:SetAttribute("Clinic", i)
end

local injuries = {} -- [player] = { hazard }
local demoBeds = {} -- [player] = { c, b } 2층 체험 중
local demoLeave -- 아래에서 정의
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
	-- 지붕 위 얼굴 프로필
	local prof = c.folder:FindFirstChild("Profile", true)
	if prof then
		prof.Enabled = c.doctor ~= nil
		if c.doctor then
			local data = playerData[c.doctor]
			local _, rk = Config.rankOf(data and data.xp or 0)
			local face = prof:FindFirstChild("Face", true)
			local nameLabel = prof:FindFirstChild("NameLabel", true)
			if face then
				face.Image = "rbxthumb://type=AvatarHeadShot&id=" .. c.doctor.UserId .. "&w=150&h=150"
			end
			if nameLabel then
				nameLabel.Text = rk.name .. " " .. c.doctor.DisplayName
			end
		end
	end
end

----------------------------------------------------------------
-- 한의원 꾸미기: 큰 인테리어(침대 추가/약국/LED) + 데코 색
----------------------------------------------------------------
local function extrasOf(c)
	local store = ServerStorage:FindFirstChild("ClinicExtras")
	return store and store:FindFirstChild("Clinic" .. c.index)
end

local function placeExtra(c, name, on)
	local store = extrasOf(c)
	local inside = c.folder.Interior:FindFirstChild(name) or c.folder:FindFirstChild(name)
	local stored = store and store:FindFirstChild(name)
	if on and stored then
		stored.Parent = (name == "TreatmentBed2" or name == "AcuRoom") and c.folder.Interior or c.folder
	elseif not on and inside and store then
		inside.Parent = store
	end
end

local function paint(part, d, lighter)
	if not part or not d then
		return
	end
	local col = Color3.fromHex(d.color)
	if lighter then
		col = col:Lerp(Color3.new(1, 1, 1), 0.25)
	end
	part.Color = col
	pcall(function()
		part.Material = Enum.Material[d.material]
	end)
end

local function applyClinic(c)
	local data = c.doctor and playerData[c.doctor]
	local upg = data and data.upg or {}
	local equip = data and data.equip or {}
	if Config.TYCOON then
		placeExtra(c, "LED", upg.led == true)
		placeExtra(c, "TreatmentBed2", upg.bed2 == true)
		placeExtra(c, "Pharmacy", upg.pharmacy == true)
	end
	local bed2 = c.folder.Interior:FindFirstChild("TreatmentBed2")
	c.beds[2].mattress = bed2 and bed2:FindFirstChild("Mattress") or nil
	-- 2층 시술실 (체험 모드는 처음부터 있음)
	local up = c.folder:FindFirstChild("Upstairs")
	for b = 3, Config.BED_COUNT do
		local bed = up and up:FindFirstChild("TreatmentBed" .. b)
		c.beds[b].mattress = bed and bed:FindFirstChild("Mattress") or nil
	end
	for _, bed in ipairs(c.beds) do
		if bed.mattress then
			bed.mattress:SetAttribute("Clinic", c.index)
		end
	end
	c.folder:SetAttribute("Beds", bed2 and 2 or 1)
	local function pick(slot)
		return Config.DecorById[equip[slot] or Config.DecorDefault[slot]]
	end
	local roots = { c.folder, extrasOf(c) }
	for _, root in ipairs(roots) do
		if root then
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("BasePart") then
					if d.Name == "Mattress" then
						paint(d, pick("bed"))
					elseif d.Name == "Partition" then
						paint(d, pick("partition"))
					elseif d.Name == "Floor" and d.Parent.Name == "Building" then
						paint(d, pick("floor"))
					elseif d.Parent.Name == "HerbCabinet" then
						if d.Name == "Body" or d.Name == "Top" then
							paint(d, pick("cabinet"))
						elseif d.Name == "Drawer" then
							paint(d, pick("cabinet"), true)
						end
					end
				end
			end
		end
	end
end

local function setOpen(c, open)
	c.open = open
	c.folder:SetAttribute("Open", open)
	local label = c.folder:FindFirstChild("SignText", true)
	if label then
		label.Text = open and "OPEN" or "CLOSED"
		label.TextColor3 = open and Color3.fromRGB(40, 160, 80) or Color3.fromRGB(200, 50, 40)
	end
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
	-- 관절 꺾기는 모든 클라이언트의 InjuryPose.lua 가 Injury/InjuryTheta 속성을 보고 그림
	-- (새 아바타 관절은 C0 를 못 바꾸는 경우가 있어서 애니메이션 위에 Transform 으로 덧씌움)
	local info = { hazard = hazardId }
	injuries[player] = info
	player:SetAttribute("InjuryTheta", Config.TH0)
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
		if first then
			reward(player, Config.FIRST_HAZARD_BONUS, 0, 0)
		end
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
	player:SetAttribute("InjuryTheta", nil)
	immune[player] = os.clock() + 4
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
		notify:FireClient(c.doctor, "PatientLeft", "환자가 혼자 교정 시작")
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
	-- 보험금 (의심도 100 넘으면 거절)
	local data = getData(patient)
	local claim = nil
	if data then
		local tier = Config.InsuranceById[data.ins] or Config.Insurance[1]
		if Config.TYCOON and tier.payout > 0 then
			local sus = patient:GetAttribute("Suspicion") or 0
			if sus >= 100 then
				claim = { tier = tier.name, amount = 0, denied = true }
			else
				claim = { tier = tier.name, amount = tier.payout }
				patient:SetAttribute("Suspicion", sus + Config.SUSPICION_PER_CLAIM)
				reward(patient, tier.payout, 0, 0)
			end
		end
		task.spawn(save, patient, data)
	end
	notify:FireClient(patient, "Healed", hid, keys, doctorName, claim)
	local result = nil
	if byDoctor and c.doctor then
		local dd = getData(c.doctor)
		if dd and hid then
			dd.cured = dd.cured + 1
			local h = Config.HazardById[hid]
			local fee, xp, gems = Config.payFor(Config.Joints[h.joint].fix, { perfect = #keys }, dd.upg.pharmacy)
			local up = reward(c.doctor, fee, xp, gems)
			result = { fee = fee, xp = xp, gems = gems, rankUp = up }
			if up then
				setBoard(c)
			end
		end
	end
	return result
end

-- 의사 자리 내놓기
local function releaseDoctor(player)
	local c = clinicOfDoctor(player)
	if not c then
		return
	end
	c.doctor = nil
	c.folder:SetAttribute("Busy", false)
	setOpen(c, false)
	for _, bed in ipairs(c.beds) do
		bed.cust = 0
		bed.treating = false
		bed.nextT = 0
		if bed.mattress then
			bed.mattress:SetAttribute("Customer", 0)
			bed.mattress:SetAttribute("Treating", false)
		end
	end
	setBoard(c)
	applyClinic(c)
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
		notify:FireClient(doctor, "PatientLeft", "환자 퇴장")
	end
end

local roleAt = {} -- 역할 고른 시각 (튜토리얼 너무 빨리 끝냈다고 하면 무시)
tutorialDone.OnServerInvoke = function(player, role, skipped)
	local data = playerData[player]
	if not data or (role ~= "doctor" and role ~= "patient") or data.tut[role] then
		return nil
	end
	if player:GetAttribute("Role") ~= role then
		return nil
	end
	if skipped == true then
		data.tut[role] = "skip"
		syncAttrs(player)
		task.spawn(save, player, data)
		return { skipped = true }
	end
	if os.clock() - (roleAt[player] or os.clock()) < 20 then
		return nil
	end
	data.tut[role] = "done"
	local up = reward(player, 0, Config.TUTORIAL_XP, 0)
	task.spawn(save, player, data)
	return { xp = Config.TUTORIAL_XP, rankUp = up }
end

chooseRole.OnServerInvoke = function(player, role)
	roleAt[player] = os.clock()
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
				applyClinic(c)
				setOpen(c, false)
				player:SetAttribute("Role", "doctor")
				player:SetAttribute("Clinic", c.index)
				return true, c.index
			end
		end
		return false, "의사 자리 꽉 참 (" .. Config.MAX_DOCTORS .. "/" .. Config.MAX_DOCTORS .. ")"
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
	-- 의술 확인 (기본 교정은 전부 가능. 나중에 미용 시술 계급 제한용)
	local h = Config.HazardById[info.hazard]
	local fix = Config.Joints[h.joint].fix
	local dd = playerData[player]
	if not Config.knowsTech(dd and dd.xp or 0, fix) then
		local _, rk = Config.techRank(fix)
		return { error = Config.Techniques[fix].name .. " 필요 · " .. rk.name .. "부터" }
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
	-- 다른 사람 화면에서도 관절이 점점 펴지도록
	c.occupant:SetAttribute("InjuryTheta", theta)
	if c.occupant ~= player then
		notify:FireClient(c.occupant, "TreatFx", q, validKey, theta)
	end
end)

treatDone.OnServerInvoke = function(player)
	for _, c in ipairs(clinics) do
		if c.treater == player and c.occupant then
			return finishTreat(c, c.occupant ~= player)
		end
	end
	return nil
end

-- 다시 태어나면 역할에 맞는 곳에서 시작, 다친 상태는 풀림
onCharacter = function(player, character)
	leaveBed(player)
	demoLeave(player)
	injuries[player] = nil
	player:SetAttribute("Injury", nil)
	player:SetAttribute("InjuryTheta", nil)
	character:WaitForChild("HumanoidRootPart", 10)
	local c = clinicOfDoctor(player)
	if c then
		local p = c.layout.spawn + Vector3.new(0, 3, -10)
		character:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, -20)))
	end
end

----------------------------------------------------------------
-- 2층 체험: 환자 플레이어가 미용침/부항/뜸 침대에 누워 직접 해 봄
----------------------------------------------------------------
demoLeave = function(player)
	local d = demoBeds[player]
	if not d then
		return
	end
	demoBeds[player] = nil
	local bed = d.c.beds[d.b]
	local doctor = bed.demoTreater
	bed.player = nil
	bed.demoTreater = nil
	bed.demoSelf = false
	bed.demoArea = nil
	bed.demoToken = (bed.demoToken or 0) + 1
	if bed.mattress then
		bed.mattress:SetAttribute("DemoTreating", false)
		bed.mattress:SetAttribute("DemoSelf", false)
		bed.mattress:SetAttribute("NeedleArea", "")
	end
	if doctor and doctor.Parent and not d.finished then
		notify:FireClient(doctor, "PatientLeft", "환자 퇴장")
	end
	bed.nextT = workspace:GetServerTimeNow() + Config.CUSTOMER_FIRST + 5
	if bed.mattress then
		bed.mattress:SetAttribute("Player", 0)
	end
	local hum, char = humanoidOf(player)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root.Anchored then
		root.Anchored = false
		if hum then
			hum.PlatformStand = false
		end
		local L = Config.bedLayout(d.c.index, d.b)
		local p = L.standSpot + Vector3.new(0, 3, 0)
		char:PivotTo(CFrame.lookAt(p, Vector3.new(L.bedCenter.X, p.Y, L.bedCenter.Z)))
	end
end

local demoChooseArea, demoBegin
local function demoLie(player, c, b)
	local bed = c.beds[b]
	if player:GetAttribute("Role") ~= "patient" or demoBeds[player] or clinicOfOccupant(player) then
		return
	end
	if not bed.mattress or bed.player or bed.cust ~= 0 then
		return
	end
	local hum, char = humanoidOf(player)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local L = Config.bedLayout(c.index, b)
	if not root or not hum or (root.Position - L.bedCenter).Magnitude > 16 then
		return
	end
	demoBeds[player] = { c = c, b = b }
	bed.player = player
	bed.mattress:SetAttribute("Player", player.UserId)
	root.Anchored = true
	hum.PlatformStand = true
	char:PivotTo(Config.lyingCFrame(L, Config.BedTech[b] == "cup"))
	bed.demoTreater = nil
	bed.demoSelf = false
	bed.demoArea = nil
	bed.mattress:SetAttribute("NeedleArea", "")
	bed.demoToken = (bed.demoToken or 0) + 1
	if Config.BedTech[b] == "needle" then
		-- 침 맞을 부위부터 고름 (안 고르면 얼굴)
		local my = bed.demoToken
		notify:FireClient(player, "DemoChoose", c.index, b)
		task.delay(Config.NEEDLE_CHOOSE_WAIT, function()
			if bed.demoToken == my and bed.player == player and not bed.demoArea then
				demoChooseArea(player, "face")
			end
		end)
		return
	end
	demoBegin(player, c, b)
end

-- 미용침 부위 고름 → 엎드릴 부위면 다시 눕히고 시작
demoChooseArea = function(player, area)
	local d = demoBeds[player]
	if not d or Config.BedTech[d.b] ~= "needle" or type(area) ~= "string" or not Config.NeedleAreas[area] then
		return
	end
	local bed = d.c.beds[d.b]
	if bed.player ~= player or bed.demoArea then
		return
	end
	bed.demoArea = area
	bed.mattress:SetAttribute("NeedleArea", area)
	local _, char = humanoidOf(player)
	if char then
		char:PivotTo(Config.lyingCFrame(Config.bedLayout(d.c.index, d.b), Config.NeedleAreas[area].prone))
	end
	demoBegin(player, d.c, d.b)
end
demoArea.OnServerEvent:Connect(demoChooseArea)

-- 의사 기다리기 또는 바로 혼자 체험
demoBegin = function(player, c, b)
	local bed = c.beds[b]
	local area = bed.demoArea
	bed.demoToken = (bed.demoToken or 0) + 1
	local my = bed.demoToken
	if c.doctor then
		-- 의사가 있으면 기다렸다가, 시간 안에 안 오면 혼자 체험
		bed.mattress:SetAttribute("DemoSelf", false)
		notify:FireClient(player, "DemoBed", c.index, b, c.doctor.DisplayName, Config.SELF_TREAT_WAIT, area)
		notify:FireClient(c.doctor, "DemoWaiting", b, player.DisplayName, area)
		task.delay(Config.SELF_TREAT_WAIT, function()
			if bed.demoToken == my and bed.player == player and not bed.demoTreater then
				bed.demoSelf = true
				bed.mattress:SetAttribute("DemoSelf", true)
				notify:FireClient(player, "DemoSelf")
			end
		end)
	else
		bed.demoSelf = true
		bed.mattress:SetAttribute("DemoSelf", true)
		notify:FireClient(player, "DemoBed", c.index, b, nil, 0, area)
	end
end

startDemoTreat.OnServerInvoke = function(doctor, b)
	local c = clinicOfDoctor(doctor)
	local bed = c and type(b) == "number" and c.beds[b]
	if not bed or not Config.BedTech[b] or not bed.player or bed.demoTreater or bed.demoSelf then
		return nil
	end
	if Config.BedTech[b] == "needle" and not bed.demoArea then
		return nil
	end
	bed.demoTreater = doctor
	bed.demoStarted = os.clock()
	bed.mattress:SetAttribute("DemoTreating", true)
	notify:FireClient(bed.player, "DemoDoctor", doctor.DisplayName)
	return bed.player.UserId
end

-- 의사 화면의 시술 장면을 누운 환자에게 그대로 (초당 너무 많이는 안 보냄)
local demoFxCount = {}
demoFx.OnServerEvent:Connect(function(doctor, ...)
	local c = clinicOfDoctor(doctor)
	if not c then
		return
	end
	local now = math.floor(os.clock())
	local fc = demoFxCount[doctor]
	if not fc or fc.t ~= now then
		fc = { t = now, n = 0 }
		demoFxCount[doctor] = fc
	end
	fc.n = fc.n + 1
	if fc.n > 40 then
		return
	end
	for b = 3, Config.BED_COUNT do
		local bed = c.beds[b]
		if bed.demoTreater == doctor and bed.player then
			demoFx:FireClient(bed.player, ...)
		end
	end
end)

demoTreatDone.OnServerInvoke = function(doctor, b, stats)
	local c = clinicOfDoctor(doctor)
	local bed = c and type(b) == "number" and c.beds[b]
	if not bed or bed.demoTreater ~= doctor or not bed.player then
		return nil
	end
	if os.clock() - (bed.demoStarted or 0) < 3 then
		return nil
	end
	local patient = bed.player
	local d = demoBeds[patient]
	if d then
		d.finished = true
	end
	stats = type(stats) == "table" and stats or {}
	local st = {
		perfect = math.clamp(math.floor(tonumber(stats.perfect) or 0), 0, 20),
		soft = math.clamp(math.floor(tonumber(stats.soft) or 0), 0, 20),
		hurt = math.clamp(math.floor(tonumber(stats.hurt) or 0), 0, 20),
		wrong = 0,
	}
	local data = playerData[doctor]
	local fee, xp, gems = Config.payFor(Config.BedTech[b], st, data and data.upg.pharmacy)
	if data then
		data.cured = data.cured + 1
	end
	local up = reward(doctor, fee, xp, gems)
	if up then
		setBoard(c)
	end
	notify:FireClient(patient, "DemoHealed", doctor.DisplayName)
	task.delay(1.5, function()
		if demoBeds[patient] == d then
			demoLeave(patient)
		end
	end)
	if data then
		task.spawn(save, doctor, data)
	end
	return { fee = fee, xp = xp, gems = gems, rankUp = up }
end

for _, c in ipairs(clinics) do
	local up = c.folder:FindFirstChild("Upstairs")
	for b = 3, Config.BED_COUNT do
		local bedModel = up and up:FindFirstChild("TreatmentBed" .. b)
		local m = bedModel and bedModel:FindFirstChild("Mattress")
		local prompt = m and m:FindFirstChild("LiePrompt")
		if prompt then
			prompt.Triggered:Connect(function(player)
				demoLie(player, c, b)
			end)
		end
	end
end

demoDone.OnServerEvent:Connect(function(player)
	demoLeave(player)
end)

-- 누운 환자 플레이어의 「어흐~」: 침대에 누워 있을 때만, 너무 자주는 안 됨
local lastVoice = {}
voiceRemote.OnServerEvent:Connect(function(player, variant)
	local onBed = false
	for _, c in ipairs(clinics) do
		if c.occupant == player then
			onBed = true
		end
	end
	if demoBeds[player] then
		onBed = true
	end
	local now = os.clock()
	if not onBed or (lastVoice[player] and now - lastVoice[player] < Config.VOICE_COOLDOWN - 0.3) then
		return
	end
	lastVoice[player] = now
	variant = math.clamp(math.floor(tonumber(variant) or 1), 1, #Config.Sounds.voice)
	voiceRemote:FireAllClients(player, variant)
end)

Players.PlayerRemoving:Connect(function(player)
	lastVoice[player] = nil
	demoFxCount[player] = nil
	roleAt[player] = nil
	demoLeave(player)
	-- 의사가 시술 중에 나가면 누운 환자는 혼자 체험으로
	for _, c in ipairs(clinics) do
		for b = 3, Config.BED_COUNT do
			local bed = c.beds[b]
			if bed.demoTreater == player and bed.player then
				bed.demoTreater = nil
				bed.demoSelf = true
				if bed.mattress then
					bed.mattress:SetAttribute("DemoTreating", false)
					bed.mattress:SetAttribute("DemoSelf", true)
				end
				notify:FireClient(bed.player, "DemoSelf", true)
			end
		end
	end
	releaseDoctor(player)
	leaveBed(player)
	injuries[player] = nil
	immune[player] = nil
	fxCount[player] = nil
end)

----------------------------------------------------------------
-- 손님: 문 OPEN 이면 침대마다 한 명씩. 40초 안에 진찰 안 하면 화나서 감
----------------------------------------------------------------
local function gap(c)
	local data = c.doctor and playerData[c.doctor]
	local k = (data and data.upg.led) and 0.7 or 1
	return (Config.CUSTOMER_GAP_MIN + math.random() * (Config.CUSTOMER_GAP_MAX - Config.CUSTOMER_GAP_MIN)) * k
end

local function fmt(sec)
	sec = math.max(0, math.ceil(sec))
	return string.format("%dm%02ds", math.floor(sec / 60), sec % 60)
end

local function setBedAttrs(bed)
	if bed.mattress then
		bed.mattress:SetAttribute("Customer", bed.cust)
		bed.mattress:SetAttribute("Treating", bed.treating)
	end
end

local function pickCustomer(c, b)
	local tech = Config.BedTech[b]
	if tech then
		-- 2층 시술실: 그 침대 시술 손님 (방금 온 손님은 피함)
		local list = Config.customersFor(tech)
		local last = c.beds[b].lastCust
		local k = math.random(1, #list)
		if list[k] == last and #list > 1 then
			k = k % #list + 1
		end
		return list[k]
	end
	local data = playerData[c.doctor]
	local xp = data and data.xp or 0
	local other = c.beds[3 - b].cust
	local pool = {}
	for i, p in ipairs(Config.Patients) do
		if Config.knowsTech(xp, p.fix) and i ~= other then
			table.insert(pool, i)
		end
	end
	if #pool == 0 then
		for i, p in ipairs(Config.Patients) do
			if Config.knowsTech(xp, p.fix) then
				table.insert(pool, i)
			end
		end
	end
	return pool[math.random(1, math.max(1, #pool))] or 1
end

local function setTimer(bed, text, color)
	local bb = bed.mattress and bed.mattress:FindFirstChild("Timer")
	if not bb then
		return
	end
	bb.Enabled = text ~= nil
	if text then
		local tl = bb:FindFirstChild("Text")
		tl.Text = text
		tl.TextColor3 = color or Color3.fromRGB(255, 244, 214)
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		local now = workspace:GetServerTimeNow()
		for _, c in ipairs(clinics) do
			local dd = c.doctor and playerData[c.doctor]
			for b, bed in ipairs(c.beds) do
				-- 침술실은 미용침(인턴부터)을 배워야 손님이 옴
				local tech = Config.BedTech[b]
				local locked = tech ~= nil and not Config.knowsTech(dd and dd.xp or 0, tech)
				if locked and bed.mattress and c.doctor and bed.cust == 0 then
					local _, rk = Config.techRank(tech)
					setTimer(bed, Config.Techniques[tech].name .. " · " .. rk.name .. "부터", Color3.fromRGB(255, 190, 220))
				elseif bed.player then
					-- 환자 플레이어가 누워서 체험 중: 손님 안 옴
					setTimer(bed, "체험 중 · " .. bed.player.DisplayName, Color3.fromRGB(255, 210, 230))
				elseif not c.doctor or not bed.mattress then
					if bed.cust ~= 0 then
						bed.cust = 0
						bed.treating = false
						setBedAttrs(bed)
					end
					setTimer(bed, nil)
				else
					if bed.cust ~= 0 then
						if bed.treating then
							-- 의사 화면이 멈췄을 때 대비
							if os.clock() - (bed.started or 0) > 240 then
								bed.cust = 0
								bed.treating = false
								bed.nextT = now + gap(c)
								setBedAttrs(bed)
								if b == 1 then
									c.folder:SetAttribute("Busy", false)
								end
							end
						elseif now > bed.untilT then
							bed.cust = 0
							bed.nextT = now + gap(c)
							if bed.mattress then
								bed.mattress:SetAttribute("LastLeave", "angry")
							end
							setBedAttrs(bed)
							notify:FireClient(c.doctor, "CustomerLeft", b)
						end
					elseif c.open then
						if bed.nextT == 0 then
							bed.nextT = now + Config.CUSTOMER_FIRST + (b - 1) * 6
						end
						if now >= bed.nextT then
							bed.cust = pickCustomer(c, b)
							bed.lastCust = bed.cust
							bed.untilT = now + Config.CUSTOMER_WALK + Config.CUSTOMER_WAIT
							if bed.mattress then
								bed.mattress:SetAttribute("LastLeave", "")
							end
							setBedAttrs(bed)
							notify:FireClient(c.doctor, "CustomerArrived", b, bed.cust)
						end
					else
						bed.nextT = 0
					end
					-- 침대 위 글자
					if bed.cust ~= 0 then
						if bed.treating then
							setTimer(bed, "치료 중")
						else
							local left = math.min(Config.CUSTOMER_WAIT, bed.untilT - now)
							setTimer(
								bed,
								"⏳ " .. math.max(0, math.ceil(left)) .. "s",
								left < 10 and Color3.fromRGB(255, 110, 96) or nil
							)
						end
					elseif c.open then
						setTimer(bed, "다음 손님까지 " .. fmt(bed.nextT - now))
					else
						setTimer(bed, "CLOSED", Color3.fromRGB(255, 140, 120))
					end
				end
			end
		end
	end
end)

-- 문 표지판 [F]: 원장만
for _, c in ipairs(clinics) do
	local prompt = c.folder:FindFirstChild("OpenPrompt", true)
	if prompt then
		prompt.Triggered:Connect(function(player)
			if c.doctor == player then
				setOpen(c, not c.open)
			end
		end)
	end
	setOpen(c, false)
	applyClinic(c)
end

startCustomer.OnServerInvoke = function(player, b)
	local c = clinicOfDoctor(player)
	local bed = c and type(b) == "number" and c.beds[b]
	if not bed or bed.cust == 0 or bed.treating then
		return nil
	end
	if b == 1 and c.occupant then
		return nil
	end
	bed.treating = true
	bed.started = os.clock()
	setBedAttrs(bed)
	if b == 1 then
		c.folder:SetAttribute("Busy", true)
	end
	return bed.cust
end

local function count(v, maxV)
	return math.clamp(math.floor(tonumber(v) or 0), 0, maxV)
end

customerDone.OnServerInvoke = function(player, b, stats)
	local c = clinicOfDoctor(player)
	local bed = c and type(b) == "number" and c.beds[b]
	if not bed or not bed.treating or bed.cust == 0 then
		return nil
	end
	if os.clock() - (bed.started or 0) < 3 then
		return nil
	end
	stats = type(stats) == "table" and stats or {}
	local st = {
		perfect = count(stats.perfect, 6),
		soft = count(stats.soft, 20),
		hurt = count(stats.hurt, 30),
		wrong = count(stats.wrong, 30),
	}
	local p = Config.patientData(bed.cust)
	local data = playerData[player]
	local fee, xp, gems = Config.payFor(p.fix, st, data and data.upg.pharmacy)
	if data then
		data.cured = data.cured + 1
	end
	local up = reward(player, fee, xp, gems)
	if up then
		setBoard(c)
	end
	bed.cust = 0
	bed.treating = false
	bed.nextT = workspace:GetServerTimeNow() + gap(c)
	if bed.mattress then
		bed.mattress:SetAttribute("LastLeave", "done")
	end
	setBedAttrs(bed)
	if b == 1 then
		c.folder:SetAttribute("Busy", false)
	end
	if data then
		task.spawn(save, player, data)
	end
	return { fee = fee, xp = xp, gems = gems, rankUp = up }
end

----------------------------------------------------------------
-- 가게: 인테리어(💰 큰 공사, 💎 데코) / 보험사
----------------------------------------------------------------
onDataChanged = function(player)
	syncAttrs(player)
	local c = clinicOfDoctor(player)
	if c then
		applyClinic(c)
	end
	local data = playerData[player]
	if data then
		task.spawn(save, player, data)
	end
end

shopRemote.OnServerInvoke = function(player, action, id)
	local data = playerData[player]
	if not data or type(action) ~= "string" or type(id) ~= "string" then
		return false, "오류"
	end
	if action == "upgrade" then
		local u = Config.UpgradeById[id]
		if not u then
			return false, "없는 상품"
		end
		if data.upg[id] then
			return false, "이미 있음"
		end
		if data.money < u.price then
			return false, "돈 부족"
		end
		data.money = data.money - u.price
		data.upg[id] = true
		onDataChanged(player)
		return true, u.name .. " 완료"
	elseif action == "decor" then
		local d = Config.DecorById[id]
		if not d then
			return false, "없는 상품"
		end
		if d.gems > 0 and not data.owned[id] then
			if data.gems < d.gems then
				return false, "보석 부족"
			end
			data.gems = data.gems - d.gems
			data.owned[id] = true
		end
		data.equip[d.slot] = id
		onDataChanged(player)
		return true, d.name .. " 장착"
	elseif action == "insurance" then
		local t = Config.InsuranceById[id]
		local cur = Config.InsuranceById[data.ins] or Config.Insurance[1]
		if not t then
			return false, "없는 상품"
		end
		if t.index <= cur.index then
			return false, "이미 더 좋은 보험"
		end
		if data.money < t.price then
			return false, "돈 부족"
		end
		data.money = data.money - t.price
		data.ins = id
		onDataChanged(player)
		return true, t.name .. " 가입"
	end
	return false, "오류"
end

-- 보험 의심도는 천천히 내려감
task.spawn(function()
	while true do
		task.wait(1)
		for _, p in ipairs(Players:GetPlayers()) do
			local sus = p:GetAttribute("Suspicion") or 0
			if sus > 0 then
				p:SetAttribute("Suspicion", math.max(0, sus - Config.SUSPICION_DECAY))
			end
		end
	end
end)

-- 보석 충전 (Developer Product)
MarketplaceService.ProcessReceipt = function(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local data = player and playerData[player]
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for _, prod in ipairs(Config.GemProducts) do
		if prod.id == info.ProductId then
			data.gems = data.gems + prod.gems
			syncAttrs(player)
			save(player, data)
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
