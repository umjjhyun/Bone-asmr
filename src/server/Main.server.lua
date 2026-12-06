-- 서버 시작점: 맵/환자 템플릿 생성, 캐릭터 스폰, 기록 저장

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

-- 맵이 만들어지기 전에 캐릭터가 떨어지지 않도록 직접 스폰
Players.CharacterAutoLoads = false

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local PatientFactory = require(script.Parent:WaitForChild("PatientFactory"))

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
remotes.Parent = ReplicatedStorage

MapBuilder.build()
PatientFactory.build()

----------------------------------------------------------------
-- 기록 (치료한 환자 수, 최고 별점). 스튜디오에서 API 접근이 꺼져 있으면 저장만 건너뜀
----------------------------------------------------------------
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("BoneASMR_v1")
end)

local function load(player)
	local data = { cured = 0, bestStars = 0, collection = {} }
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
					if Config.PatientById[pid] and type(sounds) == "table" then
						data.collection[pid] = {}
						for key, v in pairs(sounds) do
							if v == true and Config.BoneSoundByKey[key] then
								data.collection[pid][key] = true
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
	return data and data.collection or {}
end

local lastSave = {}
collect.OnServerEvent:Connect(function(player, patientId, keys)
	local data = playerData[player]
	local patient = type(patientId) == "string" and Config.PatientById[patientId]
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
