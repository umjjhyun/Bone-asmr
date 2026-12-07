-- 다친 플레이어 아바타의 관절 꺾기 (모든 클라이언트가 각자 그림)
-- 서버가 player 속성 Injury(위험 id), InjuryTheta(남은 틀어짐 도)를 정하면
-- 매 프레임 애니메이션이 정한 Transform 위에 꺾임을 덧씌움 → 걸을 때도, 누워 있을 때도 보임

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local InjuryPose = {}

local overrides = {} -- [player] = theta (치료하는 화면에서 직접 정한 값)
local state = {} -- [player] = { joint, inst, base, out }

local function findJoint(char, j)
	local part = char:FindFirstChild(j.part)
	if part then
		for _, c in ipairs(part:GetChildren()) do
			if (c:IsA("Motor6D") or c:IsA("AnimationConstraint")) and c.Name == j.motor then
				return c
			end
		end
	end
	for _, d in ipairs(char:GetDescendants()) do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d.Name == j.motor then
			return d
		end
	end
	return nil
end

-- 치료 화면에서 줄어드는 틀어짐을 바로 보여주기 위해
function InjuryPose.setOverride(player, theta)
	if player then
		overrides[player] = theta
	end
end

function InjuryPose.clearOverride(player)
	if player then
		overrides[player] = nil
	end
end

-- 내가 지난 프레임에 쓴 값 그대로인가 (소수점 오차 허용)
local function same(a, b)
	if b == nil then
		return false
	end
	local ok, eq = pcall(function()
		return a:FuzzyEq(b, 1e-4)
	end)
	if ok then
		return eq
	end
	return a == b
end

local function release(player)
	local st = state[player]
	state[player] = nil
	overrides[player] = nil
	-- 애니메이션이 꺼져 있으면(침대) 원래 Transform 으로 되돌림
	if st and st.inst and st.inst.Parent and st.out then
		pcall(function()
			if same(st.inst.Transform, st.out) then
				st.inst.Transform = st.base
			end
		end)
	end
end

local function step()
	for _, player in ipairs(Players:GetPlayers()) do
		local hid = player:GetAttribute("Injury")
		local h = hid and Config.HazardById[hid]
		local char = player.Character
		if not h or not char then
			if state[player] then
				release(player)
			end
		else
			local j = Config.Joints[h.joint]
			local st = state[player]
			if not st or st.char ~= char or st.joint ~= j or not (st.inst and st.inst.Parent) then
				if st then
					release(player)
				end
				st = { char = char, joint = j, inst = findJoint(char, j) }
				state[player] = st
			end
			if st.inst then
				local theta = overrides[player] or player:GetAttribute("InjuryTheta") or Config.TH0
				pcall(function()
					local cur = st.inst.Transform
					-- 애니메이션이 이번 프레임에 새로 정했으면 그걸 바탕으로, 아니면(애니메이션 꺼짐) 저장해 둔 바탕으로
					local base = same(cur, st.out) and st.base or cur
					local out = base * Config.injuryBend(j, theta)
					st.inst.Transform = out
					st.base = base
					st.out = out
				end)
			end
		end
	end
end

function InjuryPose.start()
	local ok = pcall(function()
		RunService.PreSimulation:Connect(step)
	end)
	if not ok then
		RunService.Stepped:Connect(step)
	end
	Players.PlayerRemoving:Connect(function(p)
		state[p] = nil
		overrides[p] = nil
	end)
end

return InjuryPose
