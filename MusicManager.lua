-- ===================================================================
--                  SKRIP MANAJER MUSIK ZONA
-- ===================================================================

-- Mengambil service yang dibutuhkan
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- Mengambil referensi
local player = Players.LocalPlayer
local musicZonesFolder = Workspace:WaitForChild("MusicZones")
local defaultMusic = SoundService:WaitForChild("DefaultMusic")

local currentZoneMusic = nil -- Variabel untuk menyimpan musik zona yang sedang aktif

-- Fungsi untuk memeriksa di zona mana pemain berada
local function checkPlayerZone()
	local character = player.Character
	if not character or not character.PrimaryPart then
		return
	end

	local playerPosition = character.PrimaryPart.Position
	local inAnyZone = false

	-- Loop ke semua part di dalam folder MusicZones
	for _, zonePart in ipairs(musicZonesFolder:GetChildren()) do
		if zonePart:IsA("BasePart") then
			-- Mendeteksi apakah pemain berada di dalam zona
			local region = Region3.new(zonePart.Position - zonePart.Size/2, zonePart.Position + zonePart.Size/2)
			local partsInRegion = Workspace:FindPartsInRegion3(region, character, 1)

			if #partsInRegion > 0 then
				inAnyZone = true
				local zoneMusic = SoundService:FindFirstChild(zonePart.Name)

				-- Jika musik zona ini belum diputar, putar sekarang
				if zoneMusic and currentZoneMusic ~= zoneMusic then
					defaultMusic:Stop() -- Matikan musik default
					if currentZoneMusic then
						currentZoneMusic:Stop() -- Matikan musik zona sbelumnya
					end

					zoneMusic:Play()
					zoneMusic.Looped = true
					currentZoneMusic = zoneMusic
				end

				return -- Keluar dari fungsi karena kita sudah menemukan zona
			end
		end
	end

	-- Jika pemain tidak berada di zona mana pun
	if not inAnyZone and not defaultMusic.IsPlaying then
		if currentZoneMusic then
			currentZoneMusic:Stop() -- Matikan musik zona terakhir
			currentZoneMusic = nil

		end
		defaultMusic:Play() -- Putar kembali musik default
	end
end

-- Menjalankan fungsi checkPlayerZone setiap frame (sangat efisien)
RunService.Heartbeat:Connect(checkPlayerZone)