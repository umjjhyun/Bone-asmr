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

-- 크랙음: 여러 변형 중 하나 + 피치 살짝 랜덤
function Sfx.crack(power)
	Sfx.play("crack", 0.9 * (power or 1), 0.94 + math.random() * 0.12)
end

return Sfx
