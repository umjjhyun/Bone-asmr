-- 누운 환자의 「어흐~」 (시원할 때 내는 소리)
-- 내가 누르면 내 화면에서 바로 나고, 서버를 거쳐 다른 사람 화면에는 내 머리 위치에서 3D 로 들림

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Voice = {}
local player = Players.LocalPlayer
local last = -100
local lastVariant = 0

-- 사람마다 목소리 높이가 조금씩 다름
local function pitchOf(pl)
	return 0.9 + ((pl.UserId % 7) * 0.035)
end

local function remote()
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Voice")
end

function Voice.start()
	task.spawn(function()
		remote().OnClientEvent:Connect(function(pl, variant)
			if pl == player or not pl.Character then
				return
			end
			local head = pl.Character:FindFirstChild("Head")
			local id = Config.Sounds.voice[variant] or Config.Sounds.voice[1]
			if not head then
				return
			end
			local s = Instance.new("Sound")
			s.SoundId = id
			s.Volume = 1.4
			s.PlaybackSpeed = pitchOf(pl)
			s.RollOffMinDistance = 8
			s.RollOffMaxDistance = 70
			s.Parent = head
			s:Play()
			s.Ended:Connect(function()
				s:Destroy()
			end)
			Voice.bubble(head)
		end)
	end)
end

-- 머리 위에 잠깐 「어흐~」 글자
function Voice.bubble(head)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 40)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 70
	bb.Adornee = head
	bb.Parent = head
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "어흐~"
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 236, 200)
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	task.spawn(function()
		for i = 1, 20 do
			bb.StudsOffset = Vector3.new(0, 2.2 + i * 0.05, 0)
			t.TextTransparency = math.max(0, (i - 10) / 10)
			t.TextStrokeTransparency = 0.2 + math.max(0, (i - 10) / 12)
			task.wait(0.06)
		end
		bb:Destroy()
	end)
end

-- 쿨타임 남은 시간 (초)
function Voice.cooldownLeft()
	return math.max(0, Config.VOICE_COOLDOWN - (os.clock() - last))
end

-- 돌려줌: 실제로 냈으면 true (쿨타임 중이면 무시)
function Voice.say()
	local now = os.clock()
	if now - last < Config.VOICE_COOLDOWN then
		return false
	end
	last = now
	-- 같은 소리 연속으로 안 나게
	local n = #Config.Sounds.voice
	local variant = math.random(1, n)
	if n > 1 and variant == lastVariant then
		variant = variant % n + 1
	end
	lastVariant = variant
	Sfx.play(Config.Sounds.voice[variant], 1, pitchOf(player))
	remote():FireServer(variant)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if head then
		Voice.bubble(head)
	end
	return true
end

return Voice
