-- AdminTool.server.lua — FINAL (no auto-admin for new players/VIP)
-- Roles:
--  - Player biasa: no UI
--  - Admin: tools penuh (tanpa grant)
--  - Owner: tools penuh + Add/Remove Admin (OWNER ONLY)
--
-- Persistent Admin DB via DataStore: hanya Owner yang boleh ubah.

local Players           = game:GetService("Players")
local RS                = game:GetService("ReplicatedStorage")
local Lighting          = game:GetService("Lighting")
local DataStoreService  = game:GetService("DataStoreService")

-- ===== Remotes =====
local Folder = RS:FindFirstChild("AdminTool_Remotes") or Instance.new("Folder", RS)
Folder.Name = "AdminTool_Remotes"

local function ensure(name, class)
	local o = Folder:FindFirstChild(name)
	if o then return o end
	o = Instance.new(class); o.Name = name; o.Parent = Folder
	return o
end

local GetAdminState  = ensure("GetAdminState","RemoteFunction")
local AdminAction    = ensure("AdminAction","RemoteEvent")
local AdminState     = ensure("AdminState","RemoteEvent")
local AdminBroadcast = ensure("AdminBroadcast","RemoteEvent")
local AdminFX        = ensure("AdminFX","RemoteEvent")

-- ===== Owner detection (Created By) =====
local function isServerOwner(plr: Player): boolean
	if game.CreatorType == Enum.CreatorType.User then
		return plr.UserId == game.CreatorId
	else
		local ok, rank = pcall(function() return plr:GetRankInGroup(game.CreatorId) end)
		return ok and rank == 255 -- ganti jika rank owner grup berbeda
	end
end

-- ===== Persistent Admin DB =====
local ADMIN_DS      = DataStoreService:GetDataStore("AdminTool_Admins_v1")
local ADMIN_KEY     = "AdminIds"  -- simpan array userId
local AdminSet      = {}          -- cache: [userId]=true
local FlyOn         = {}          -- [userId]=bool

local function loadAdminSet()
	local ok, data = pcall(function()
		return ADMIN_DS:GetAsync(ADMIN_KEY)
	end)
	if ok and typeof(data) == "table" then
		AdminSet = {}
		for _,uid in ipairs(data) do
			if typeof(uid) == "number" then
				AdminSet[uid] = true
			end
		end
	else
		AdminSet = {}
	end
end

local function dumpAdminSetToArray()
	local arr = {}
	for uid,_ in pairs(AdminSet) do table.insert(arr, uid) end
	table.sort(arr)
	return arr
end

local function saveAdminSet()
	local arr = dumpAdminSetToArray()
	local ok, err = pcall(function()
		ADMIN_DS:SetAsync(ADMIN_KEY, arr)
	end)
	if not ok then warn("[AdminTool] Save failed: ", err) end
	return ok
end

local function addAdmin(uid: number)
	if uid and uid > 0 then
		AdminSet[uid] = true
		saveAdminSet()
	end
end

local function removeAdmin(uid: number)
	if uid and uid > 0 then
		AdminSet[uid] = nil
		saveAdminSet()
	end
end

-- initial load
loadAdminSet()

-- ===== Core helpers =====
local function isAdmin(p: Player): boolean
	if not p then return false end
	if isServerOwner(p) then return true end         -- Owner selalu admin (tanpa DB)
	return AdminSet[p.UserId] == true                -- HANYA dari DB
end

local function humOf(p: Player): Humanoid?
	local ch = p.Character
	return ch and ch:FindFirstChildOfClass("Humanoid") or nil
end

local function findPlayerByNameOrId(token: string?): Player?
	if not token or token=="" then return nil end
	local id = tonumber(token)
	if id then
		for _,pl in ipairs(Players:GetPlayers()) do
			if pl.UserId == id then return pl end
		end
	end
	token = token:lower()
	for _,pl in ipairs(Players:GetPlayers()) do
		if pl.Name:lower():find(token,1,true) or (pl.DisplayName and pl.DisplayName:lower():find(token,1,true)) then
			return pl
		end
	end
	return nil
end

-- ===== Lists & State =====
local function collectLists()
	local adminNames, vipNames = {}, {}
	for _,pl in ipairs(Players:GetPlayers()) do
		if isAdmin(pl) then table.insert(adminNames, pl.Name) end
		if pl:GetAttribute("IsVIP") == true then table.insert(vipNames, pl.Name) end
	end
	table.sort(adminNames); table.sort(vipNames)
	return adminNames, vipNames
end

local function pushStateTo(plr: Player)
	local admins, vips = collectLists()
	AdminState:FireClient(plr, {
		isAdmin = isAdmin(plr),
		isOwner = isServerOwner(plr),
		admins  = admins,
		vips    = vips,
	})
end

local function pushStateToAll()
	local admins, vips = collectLists()
	for _,pl in ipairs(Players:GetPlayers()) do
		AdminState:FireClient(pl, {
			isAdmin = isAdmin(pl),
			isOwner = isServerOwner(pl),
			admins  = admins,
			vips    = vips,
		})
	end
end

-- ===== Scale utils =====
local function getCurrentScale(char: Model): number
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum:FindFirstChild("BodyHeightScale") then
		return hum.BodyHeightScale.Value
	end
	return char:GetAttribute("ScaleFactor") or 1
end

local function applyScale(char: Model, factor: number)
	factor = math.clamp(factor, 0.1, 8)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and (hum:FindFirstChild("BodyHeightScale") or hum:FindFirstChild("BodyWidthScale") or hum:FindFirstChild("BodyDepthScale") or hum:FindFirstChild("HeadScale")) then
		for _,n in ipairs({"BodyDepthScale","BodyHeightScale","BodyWidthScale","HeadScale"}) do
			local v = hum:FindFirstChild(n)
			if v and v:IsA("NumberValue") then v.Value = factor end
		end
	else
		pcall(function() char:ScaleTo(factor) end)
	end
	char:SetAttribute("ScaleFactor", factor)
end

-- ===== Lifecycle =====
Players.PlayerAdded:Connect(function(plr)
	-- PENTING: Tidak ada auto-admin di sini.
	-- Set atribut hanya sebagai indikator UI (bukan sumber kebenaran).
	plr:SetAttribute("IsAdmin", isAdmin(plr))   -- Owner ? true; Player baru/VIP ? false

	plr:GetAttributeChangedSignal("IsVIP"):Connect(pushStateToAll)

	plr.CharacterAdded:Connect(function(char)
		char:WaitForChild("Humanoid", 5)
		local saved = char:GetAttribute("ScaleFactor")
		if saved then applyScale(char, saved) end
		if FlyOn[plr.UserId] then
			AdminFX:FireClient(plr, {type="fly", enabled=true, speed=80})
		end
	end)

	pushStateTo(plr)
end)

Players.PlayerRemoving:Connect(function(plr)
	FlyOn[plr.UserId] = nil
end)

-- ===== RPC =====
GetAdminState.OnServerInvoke = function(plr)
	local admins, vips = collectLists()
	return { isAdmin = isAdmin(plr), isOwner = isServerOwner(plr), admins = admins, vips = vips }
end

-- ===== Actions =====
AdminAction.OnServerEvent:Connect(function(sender, payload)
	if type(payload) ~= "table" then return end
	local action = payload.action
	local target = payload.target

	-- OWNER ONLY: Grant/Revoke (update DB permanen)
	if action=="add_admin" or action=="remove_admin" then
		if not isServerOwner(sender) then return end
		local tp = findPlayerByNameOrId(target); if not tp then return end

		if action=="add_admin" then
			addAdmin(tp.UserId)                         -- simpan ke DataStore
			tp:SetAttribute("IsAdmin", true)           -- untuk UI client target
			pushStateToAll()
			AdminBroadcast:FireAllClients({text=("[ADMIN] %s granted admin by %s"):format(tp.Name, sender.Name)})

		else -- remove_admin
			if isServerOwner(tp) then return end       -- owner tidak bisa dicabut
			removeAdmin(tp.UserId)                     -- hapus dari DataStore
			tp:SetAttribute("IsAdmin", false)
			FlyOn[tp.UserId] = nil
			pushStateToAll()
			AdminBroadcast:FireAllClients({text=("[ADMIN] %s removed admin by %s"):format(tp.Name, sender.Name)})
		end
		return
	end

	-- Admin-only di bawah
	if not isAdmin(sender) then return end

	-- SELF
	if action=="fly_toggle" then
		FlyOn[sender.UserId] = not FlyOn[sender.UserId]
		AdminFX:FireClient(sender, {type="fly", enabled=FlyOn[sender.UserId], speed=80})

	elseif action=="god_on" or action=="god_off" then
		local hum = humOf(sender); if not hum then return end
		if action=="god_on" then hum.MaxHealth=1e9; hum.Health=hum.MaxHealth
		else hum.MaxHealth=100; hum.Health=math.min(hum.Health,100) end

		-- TARGETED
	elseif action=="fling_kill" then
		local tp = findPlayerByNameOrId(target); if not tp then return end
		local hrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart"); if not hrp then return end
		hrp.AssemblyLinearVelocity = Vector3.new(0,200,0)
		task.delay(0.6, function()
			local hum = tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.Health = 0 end
		end)

	elseif action=="tp_to" then
		local tp = findPlayerByNameOrId(target); if not tp then return end
		local sChar,tChar = sender.Character, tp.Character
		if sChar and tChar then
			local shrp=sChar:FindFirstChild("HumanoidRootPart"); local thrp=tChar:FindFirstChild("HumanoidRootPart")
			if shrp and thrp then shrp.CFrame = thrp.CFrame + Vector3.new(0,2,0) end
		end

	elseif action=="tp_here" then
		local tp=findPlayerByNameOrId(target); if not tp then return end
		local sChar,tChar = sender.Character, tp.Character
		if sChar and tChar then
			local shrp=sChar:FindFirstChild("HumanoidRootPart"); local thrp=tChar:FindFirstChild("HumanoidRootPart")
			if shrp and thrp then thrp.CFrame = shrp.CFrame + Vector3.new(0,2,0) end
		end

	elseif action=="kick" then
		local tp=findPlayerByNameOrId(target); if not tp then return end
		tp:Kick(payload.reason or "Kicked")

		-- RESIZE
	elseif action=="scale_inc" or action=="scale_dec" or action=="scale_reset" then
		local tp=findPlayerByNameOrId(target); if not tp or not tp.Character then return end
		local step = tonumber(payload.step) or 0.2
		local cur  = getCurrentScale(tp.Character)
		local new  = (action=="scale_inc" and (cur+step)) or (action=="scale_dec" and (cur-step)) or 1
		new = math.clamp(new, 0.1, 8)
		applyScale(tp.Character, new)

		-- WORLD TIME
	elseif action=="time_day" then Lighting.ClockTime=13
	elseif action=="time_night" then Lighting.ClockTime=0
	elseif action=="time_add_hour" then Lighting.ClockTime=(Lighting.ClockTime+1)%24
	elseif action=="time_sub_hour" then Lighting.ClockTime=(Lighting.ClockTime-1)%24

		-- BROADCAST
	elseif action=="broadcast" then
		local text = tostring(payload.text or "")
		if text ~= "" then AdminBroadcast:FireAllClients({text=text}) end
	end
end)

