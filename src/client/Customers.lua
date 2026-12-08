-- 한의원 손님(NPC) 보여주기: 서버가 침대 Mattress 의 Customer 속성을 정하면
-- 모든 플레이어 화면에서 손님이 문으로 들어와 침대 옆에 서고, 화나면 💢 하고 나감
-- 진찰하는 의사는 Customers.take 로 그 손님을 넘겨받아 직접 다룸

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PatientCtl = require(script.Parent:WaitForChild("PatientCtl"))

local Customers = {}

local entries = {} -- ["i:b"] = { ctl, cust, L, taken, lying }

local function mattressOf(i, b)
	local folder = workspace:FindFirstChild("Clinic" .. i)
	local interior = folder and folder:FindFirstChild("Interior")
	if folder and Config.isUpstairs(b) then
		interior = folder:FindFirstChild("Upstairs")
	end
	local bed = interior and interior:FindFirstChild(b == 1 and "TreatmentBed" or ("TreatmentBed" .. b))
	return bed and bed:FindFirstChild("Mattress")
end
Customers.mattressOf = mattressOf

local function bubble(ctl, text)
	local head = ctl.model:FindFirstChild("Head")
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(200, 40)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.Adornee = head
	bb.Parent = head
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.new(1, 1, 1)
	t.TextColor3 = Color3.fromRGB(200, 40, 30)
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.Text = text
	t.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = t
end

local function leave(e, how)
	local ctl = e.ctl
	if not ctl.model or not ctl.model.Parent then
		return
	end
	if e.lying then
		ctl:standFacing(e.L.standSpot, e.L.door)
	end
	if how == "angry" then
		bubble(ctl, "💢 너무 오래 기다렸잖아요!")
	end
	-- 들어온 길을 거꾸로
	local back = {}
	for k = #e.L.entry, 1, -1 do
		table.insert(back, e.L.entry[k])
	end
	table.insert(back, e.L.entry[1] + Vector3.new(0, 0, 8))
	ctl:walkPath(back, 9, function()
		ctl:destroy()
	end)
end

local function spawnFor(i, b, cust)
	local L = Config.bedLayout(i, b)
	local ctl = PatientCtl.spawn(cust, L)
	if not ctl then
		return nil
	end
	ctl.humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local path = {}
	for k = 2, #L.entry do
		table.insert(path, L.entry[k])
	end
	table.insert(path, L.standSpot)
	ctl:standFacing(L.entry[1], L.entry[2] or L.standSpot)
	ctl:walkPath(path, L.upstairs and 9 or 7, function()
		ctl:standFacing(L.standSpot, L.bedCenter)
	end)
	return { ctl = ctl, cust = cust, L = L }
end

local function step()
	for i = 1, Config.CLINIC_COUNT do
		for b = 1, Config.BED_COUNT do
			local key = i .. ":" .. b
			local m = mattressOf(i, b)
			local cust = m and m:GetAttribute("Customer") or 0
			local e = entries[key]
			if e and e.taken then
				-- 의사가 진찰 중 (끝나면 의사 쪽에서 모델을 없앰)
				if cust == 0 then
					entries[key] = nil
				end
			else
				if e and e.cust ~= cust then
					leave(e, m and m:GetAttribute("LastLeave") or "")
					entries[key] = nil
					e = nil
				end
				if not e and cust ~= 0 then
					e = spawnFor(i, b, cust)
					entries[key] = e
				end
				if e and m and m:GetAttribute("Treating") and not e.lying then
					-- 다른 사람 화면: 진찰 중인 손님은 침대에 누움
					e.lying = true
					e.ctl:layOnBed()
				end
			end
		end
	end
end

function Customers.start()
	task.spawn(function()
		while true do
			pcall(step)
			task.wait(0.2)
		end
	end)
end

-- 진찰 시작: 이 손님은 이제 의사 화면이 직접 움직임
function Customers.take(i, b)
	local e = entries[i .. ":" .. b]
	if not e then
		return nil
	end
	e.taken = true
	e.ctl.moveToken = e.ctl.moveToken + 1
	return e.ctl
end

return Customers
