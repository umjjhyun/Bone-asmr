-- 효과음 재생 (내 화면에서만 들림)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Sfx = {}

local group = Instance.new("SoundGroup")
group.Name = "BoneSfx"
group.Volume = 1
group.Parent = SoundService

local function idFor(name)
	-- "rbxassetid://..." 를 직접 넘겨도 됨 (뼈소리 라이브러리)
	if string.sub(name, 1, 13) == "rbxassetid://" then
		return name
	end
	local v = Config.Sounds[name]
	if type(v) == "table" then
		return v[math.random(1, #v)]
	end
	return v
end

-- 한 번 재생. volume 0~1, speed 는 피치(1 = 원래)
function Sfx.play(name, volume, speed)
	local id = idFor(name)
	if not id then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.8
	s.PlaybackSpeed = speed or 1
	s.SoundGroup = group
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
	task.delay(5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
	return s
end

-- 반복 재생용 소리 (삐걱, 배경음). 반환된 Sound 의 Volume/PlaybackSpeed 를 바꿔 쓰고 Stop/Destroy
function Sfx.loop(name, volume)
	local s = Instance.new("Sound")
	s.SoundId = idFor(name)
	s.Looped = true
	s.Volume = volume or 0.5
	s.SoundGroup = group
	s.Parent = SoundService
	s:Play()
	return s
end

-- 모든 소리를 미리 불러오고, 실패한 것을 onDone(실패 목록 문자열 또는 nil) 으로 알려줌
function Sfx.preload(onDone)
	local ContentProvider = game:GetService("ContentProvider")
	local sounds = {}
	local names = {}
	local all = {}
	for name, v in pairs(Config.Sounds) do
		all[name] = v
	end
	for _, b in ipairs(Config.BoneSounds) do
		all["bone " .. b.key] = b.id
	end
	for name, v in pairs(all) do
		local ids = type(v) == "table" and v or { v }
		for _, id in ipairs(ids) do
			local snd = Instance.new("Sound")
			snd.SoundId = id
			snd.Parent = SoundService
			table.insert(sounds, snd)
			names[id] = name
		end
	end
	task.spawn(function()
		local failed = {}
		local ok, err = pcall(function()
			ContentProvider:PreloadAsync(sounds, function(contentId, status)
				if status ~= Enum.AssetFetchStatus.Success then
					table.insert(failed, (names[contentId] or "?") .. " " .. contentId .. " → " .. tostring(status))
				end
			end)
		end)
		if not ok then
			table.insert(failed, "PreloadAsync 오류: " .. tostring(err))
		end
		-- 길이가 0이면 실제로는 못 불러온 것
		for _, snd in ipairs(sounds) do
			if snd.TimeLength <= 0 and not snd.IsLoaded then
				local entry = (names[snd.SoundId] or "?") .. " " .. snd.SoundId .. " → 로드 안 됨"
				local dup = false
				for _, f in ipairs(failed) do
					if string.find(f, snd.SoundId, 1, true) then
						dup = true
					end
				end
				if not dup then
					table.insert(failed, entry)
				end
			end
			snd:Destroy()
		end
		if #failed > 0 then
			onDone(table.concat(failed, "\n"))
		else
			onDone(nil)
		end
	end)
end

-- 크랙음: 여러 변형 중 하나 + 피치 살짝 랜덤
function Sfx.crack(power)
	Sfx.play("crack", 0.9 * (power or 1), 0.94 + math.random() * 0.12)
end

return Sfx
