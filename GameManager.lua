-- ===================================================================
--                  	   SKRIP GAME MANAGER 
-- ===================================================================

-- BAGIAN PERSIAPAN:
-- Mengambil service-service bawaan Roblox untuk berbagai keperluan
local Players = game:GetService("Players") -- Untuk mengelola pemain
local DataStoreService = game:GetService("DataStoreService") -- Untuk menyimpan data
local Workspace = game:GetService("Workspace") -- Untuk mengakses objek di dunia game
local ReplicatedStorage = game:GetService("ReplicatedStorage") -- Untuk komunikasi Client-Server

-- Menyiapkan "brankas online" untuk menyimpan data pemain secara permanen
local stageDataStore = DataStoreService:GetDataStore("PlayerStageData_v3") -- Menyimpan stage terakhir
local subStageDataStore = DataStoreService:GetDataStore("PlayerSubStageData_v1") -- Menyimpan sub-stage terakhir
local crownsDataStore = DataStoreService:GetOrderedDataStore("CrownsData_v2") -- Menyimpan data Crown untuk leaderboard global
local deathsDataStore = DataStoreService:GetOrderedDataStore("DeathsData_v2") -- Menyimpan data Kematian untuk leaderboard global
local speedrunDataStore = DataStoreService:GetOrderedDataStore("SpeedrunData_v1") -- Menyimpan waktu speedrun terbaik

-- Mengambil referensi objek-objek penting di dalam Workspace
local checkpointsFolder = Workspace:WaitForChild("Checkpoints") -- Folder untuk checkpoint utama
local subCheckpointsFolder = Workspace:WaitForChild("SubCheckpoints") -- Folder untuk sub-checkpoint
local finishPart = Workspace:WaitForChild("FinishPart") -- Part garis finis
local resetPart = Workspace:WaitForChild("ResetPart") -- Part untuk reset
local startPoint = Workspace:WaitForChild("SpawnLocation") -- Titik spawn awal

-- Mengambil "kurir" untuk komunikasi antara server dan client
local showStageEvent = ReplicatedStorage:WaitForChild("ShowStageAnnounce") -- Untuk menampilkan UI "Stage"
local speedrunTimerEvent = ReplicatedStorage:WaitForChild("SpeedrunTimerEvent") -- Untuk mengontrol timer speedrun
local requestResetEvent = ReplicatedStorage:WaitForChild("RequestResetEvent")

-- Tabel untuk menyimpan waktu mulai speedrun setiap pemain (hanya ada selama server berjalan)
local speedrunStartTimes = {}

-- ===================================================================
-- FUNGSI SAAT PEMAIN MASUK
-- ===================================================================
local function onPlayerAdded(player)
	-- Membuat semua stats (nilai) yang dibutuhkan oleh seorang pemain

	-- Folder 'leaderstats' akan otomatis ditampilkan Roblox sebagai papan skor di kanan atas
	local leaderstats = Instance.new("Folder", player)
	leaderstats.Name = "leaderstats"

	-- Nilai 'Crown' yang akan muncul di papan skor
	local crown = Instance.new("IntValue", leaderstats)
	crown.Name = "Crown"

	-- Nilai 'Dead' yang akan muncul di papan skor
	local dead = Instance.new("IntValue", leaderstats)
	dead.Name = "Dead"

	-- Nilai 'Stage' yang tersembunyi (tidak di dalam leaderstats) untuk menyimpan progres
	local stage = Instance.new("IntValue", player)
	stage.Name = "Stage"
	stage.Value = 0

	-- Nilai 'SubStage' yang tersembunyi untuk menyimpan progres sub-checkpoint
	local subStage = Instance.new("StringValue", player)
	subStage.Name = "SubStage"
	subStage.Value = ""

	-- Nilai 'SudahMenang' untuk mencegah penambahan Crown berkali-kali di mode normal
	local sudahMenang = Instance.new("BoolValue", player)
	sudahMenang.Name = "SudahMenang"
	sudahMenang.Value = false

	-- Nilai 'IsSpeedrunMode' untuk menandai apakah pemain sedang dalam mode speedrun
	local isSpeedrunMode = Instance.new("BoolValue", player)
	isSpeedrunMode.Name = "IsSpeedrunMode"
	isSpeedrunMode.Value = false

	local isHardcoreMode = Instance.new("BoolValue", player)
	isHardcoreMode.Name = "IsHardcoreMode"
	isHardcoreMode.Value = false
	
	-- Memuat semua data pemain yang tersimpan dari sesi sebelumnya
	local userId = player.UserId
	-- 'pcall' digunakan agar game tidak error jika DataStore sedang offline
	local s1, savedStage = pcall(function() return stageDataStore:GetAsync(userId) end)
	if s1 and savedStage then stage.Value = savedStage end

	local s2, savedSubStage = pcall(function() return subStageDataStore:GetAsync(userId) end)
	if s2 and savedSubStage then subStage.Value = savedSubStage end

	local s3, savedCrowns = pcall(function() return crownsDataStore:GetAsync(userId) end)
	if s3 and savedCrowns then crown.Value = savedCrowns else crown.Value = 0 end

	local s4, savedDeaths = pcall(function() return deathsDataStore:GetAsync(userId) end)
	if s4 and savedDeaths then dead.Value = savedDeaths else dead.Value = 0 end

	-- Mengosongkan data speedrun dari sesi sebelumnya saat pemain baru masuk
	speedrunStartTimes[userId] = nil

	-- Fungsi yang berjalan setiap kali karakter pemain muncul (masuk pertama kali atau setelah mati)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid")
		local rootPart = character:WaitForChild("HumanoidRootPart")

		-- Event yang aktif setiap kali pemain mati
		humanoid.Died:Connect(function()
			dead.Value = dead.Value + 1 -- Tambah 1 ke statistik kematian
			-- Logika cancel speedrun sudah dihapus, jadi timer akan terus berjalan
			if player.IsHardcoreMode.Value == true then
				-- Matikan semua mode
				player.IsHardcoreMode.Value = false
				if player.IsSpeedrunMode.Value == true then
					player.IsSpeedrunMode.Value = false
					speedrunStartTimes[player.UserId] = nil
					speedrunTimerEvent:FireClient(player, "cancel")
				end
			end
		end)

		-- Logika untuk respawn di checkpoint yang sesuai
		task.wait(0.1) -- Menunggu sesaat agar semua termuat dengan benar
		
		-- Cek jika Hardcore. Jika ya, jangan teleport.
		if player.IsHardcoreMode.Value == true then
			rootPart.CFrame = startPoint.CFrame * CFrame.new(0, 3, 0)
			return -- Hentikan fungsi respawn di sini
		end
		
		local targetCheckpoint = nil
		-- Prioritas pertama: cek apakah ada sub-checkpoint yang tersimpan
		if player.SubStage.Value ~= "" then
			targetCheckpoint = subCheckpointsFolder:FindFirstChild(player.SubStage.Value)
		end
		-- Prioritas kedua: jika tidak ada sub-checkpoint, cari checkpoint utama
		if not targetCheckpoint and player.Stage.Value > 0 then
			targetCheckpoint = checkpointsFolder:FindFirstChild(tostring(player.Stage.Value))
		end
		-- Jika salah satu checkpoint ditemukan, pindahkan pemain ke sana
		if targetCheckpoint then
			rootPart.CFrame = targetCheckpoint.CFrame * CFrame.new(0, 3, 0)
		end
	end)

	-- Event yang aktif setiap kali nilai 'Crown' atau 'Dead' berubah
	-- Ini digunakan untuk mengupdate leaderboard sepanjang masa (All-Time) secara real- time
	crown.Changed:Connect(function(newValue)
		pcall(function()
			crownsDataStore:SetAsync(userId, newValue)
		end)
	end)

	dead.Changed:Connect(function(newValue)
		pcall(function()
			deathsDataStore:SetAsync(userId, newValue)
		end)
	end)
end

-- ===================================================================
-- FUNGSI SAAT PEMAIN KELUAR
-- ===================================================================
local function onPlayerRemoving(player)
	-- Menyimpan progres stage dan substage pemain ke DataStore
	pcall(function()
		stageDataStore:SetAsync(player.UserId, player.Stage.Value)
		subStageDataStore:SetAsync(player.UserId, player.SubStage.Value)
	end)

	-- Menghapus data waktu mulai speedrun dari memori server
	speedrunStartTimes[player.UserId] = nil
end

-- ===================================================================
-- SENSOR SENTUHAN CHECKPOINT
-- ===================================================================
-- Loop ini akan berjalan satu kali saat server dimulai
-- Ia akan "memasang sensor" pada setiap Part di dalam folder Checkpoints
for _, checkpoint in ipairs(checkpointsFolder:GetChildren()) do
	if checkpoint:IsA("BasePart") then
		-- Event yang aktif saat sebuah Part disentuh
		checkpoint.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			-- Hanya update stage jika pemain mencapai checkpoint baru yang lebih tinggi
			if player and not player.IsHardcoreMode.Value then
				local stageValue = player.Stage
				local checkpointNumber = tonumber(checkpoint.Name)
				if checkpointNumber and checkpointNumber > stageValue.Value then
					stageValue.Value = checkpointNumber
					player.SubStage.Value = "" -- Reset sub-stage

					-- Hanya tampilkan pengumuman "Stage ..." di mode normal
					if not player.IsSpeedrunMode.Value then
						showStageEvent:FireClient(player, "Stage " .. checkpoint.Name)
					end
				end
			end
		end)
	end
end

-- ===================================================================
-- SENSOR SENTUHAN SUB-CHECKPOINT
-- ===================================================================
for _, subCheckpoint in ipairs(subCheckpointsFolder:GetChildren()) do
	if subCheckpoint:IsA("BasePart") then
		subCheckpoint.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player and not player.IsHardcoreMode.Value then
				player.SubStage.Value = subCheckpoint.Name
			end
		end)
	end
end

-- ===================================================================
-- SENSOR FINISH PART (DENGAN SPEEDRUN)
-- ===================================================================
finishPart.Touched:Connect(function(hit)
	local player = Players:GetPlayerFromCharacter(hit.Parent)
	if not player then return end

	-- Cek jika pemain baru saja menyelesaikan sesuatu (belum menang)
	if player.SudahMenang.Value == false then

		-- Jika dalam mode Speedrun (dan mungkin juga Hardcore)
		if player.IsSpeedrunMode.Value == true then
			local userId = player.UserId
			local startTime = speedrunStartTimes[userId]

			if startTime then
				local duration = tick() - startTime
				local milliseconds = math.floor(duration * 1000)

				pcall(function()
					local currentBest = speedrunDataStore:GetAsync(userId)
					if not currentBest or milliseconds < currentBest then
						speedrunDataStore:SetAsync(userId, milliseconds)
					end
				end)

				speedrunTimerEvent:FireClient(player, "finish", milliseconds)
				speedrunStartTimes[userId] = nil
				player.IsSpeedrunMode.Value = false
			end
		end

		-- Jika dalam mode Hardcore (bisa jadi bersamaan dengan speedrun)
		if player.IsHardcoreMode.Value == true then
			player.leaderstats.Crown.Value = player.leaderstats.Crown.Value + 10 -- Hadiah Hardcore
			player.IsHardcoreMode.Value = false -- Selesaikan mode Hardcore

			-- Jika ini hanya mode Normal (bukan speedrun dan bukan hardcore)
		elseif not player.IsSpeedrunMode.Value and not player.IsHardcoreMode.Value then
			player.leaderstats.Crown.Value = player.leaderstats.Crown.Value + 1 -- Hadiah Normal
		end

		player.SudahMenang.Value = true -- Tandai sudah menang
	end
end)

-- ===================================================================
-- SENSOR RESET PART (DENGAN SPEEDRUN)
-- ===================================================================
resetPart.Touched:Connect(function(hit)
	local player = Players:GetPlayerFromCharacter(hit.Parent)
	if player then
		player.SudahMenang.Value = false
		player.Stage.Value = 0
		player.SubStage.Value = ""

		if player.IsSpeedrunMode.Value then
			player.IsSpeedrunMode.Value = false
			speedrunStartTimes[player.UserId] = nil
			speedrunTimerEvent:FireClient(player, "cancel")
		end

		-- BARU: Reset Hardcore Mode
		if player.IsHardcoreMode.Value then
			player.IsHardcoreMode.Value = false
		end

		local character = player.Character
		if character then
			local humanoid = character:FindFirstChildWhichIsA("Humanoid")
			if humanoid and humanoid.Health > 0 then
				humanoid.Health = 0
			end
		end
	end
end)

-- ===================================================================
-- SENSOR PART PEMILIHAN MODE (DIUBAH)
-- ===================================================================

-- Fungsi helper untuk mereset pemain dan memulai mode
local function startMode(player)
	player.Stage.Value = 0
	player.SubStage.Value = ""
	player.SudahMenang.Value = false

	local character = player.Character
	if character and character:FindFirstChild("HumanoidRootPart") then
		character.HumanoidRootPart.CFrame = startPoint.CFrame * CFrame.new(0, 3, 0)
	end
end

-- Fungsi untuk mengecek apakah pemain sedang dalam mode APAPUN
local function isPlayerInAMode(player)
	return player.IsSpeedrunMode.Value or player.IsHardcoreMode.Value
end

-- SENSOR SPEEDRUN START PART (Logika tidak berubah)
local speedrunStartPart = Workspace:WaitForChild("SpeedrunStartPart")
if speedrunStartPart then
	speedrunStartPart.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		-- Mulai hanya jika belum dalam mode apapun
		if player and not isPlayerInAMode(player) then
			startMode(player) -- Reset progres
			player.IsSpeedrunMode.Value = true
			speedrunStartTimes[player.UserId] = tick()
			speedrunTimerEvent:FireClient(player, "start")

		end

	end)
else
	warn("SpeedrunStartPart tidak ditemukan!")
end

-- BARU: SENSOR HARDCORE START PART
local hardcoreStartPart = Workspace:WaitForChild("HardcoreModePart")
if hardcoreStartPart then
	hardcoreStartPart.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		-- Mulai hanya jika belum dalam mode apapun
		if player and not isPlayerInAMode(player) then
			startMode(player) -- Reset progres
			player.IsHardcoreMode.Value = true

			-- TAMBAHAN BARU: Kirim sinyal pengumuman ke client
			showStageEvent:FireClient(player, "Hardmode","Jangan Mati! Crown +10")
		end
	end)
else
	warn("HardcoreModePart tidak ditemukan! Buat Part bernama 'HardcoreModePart' di Workspace.")
end

-- ===================================================================
-- PENDENGAR SINYAL (REMOTE EVENT)
-- ===================================================================

-- PENDENGAR SINYAL UNTUK MERESET PEMAIN (DARI GUI)
requestResetEvent.OnServerEvent:Connect(function(player)
	-- Reset semua status
	player.SudahMenang.Value = false
	player.Stage.Value = 0
	player.SubStage.Value = ""

	if player.IsSpeedrunMode.Value then
		player.IsSpeedrunMode.Value = false
		speedrunStartTimes[player.UserId] = nil
		speedrunTimerEvent:FireClient(player, "cancel")
	end

	-- BARU: Reset Hardcore Mode
	if player.IsHardcoreMode.Value then
		player.IsHardcoreMode.Value = false
	end

	-- Bunuh pemain
	local character = player.Character
	if character then
		local humanoid = character:FindFirstChildWhichIsA("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = 0
		end
	end
end)

-- ===================================================================
-- MENGHUBUNGKAN FUNGSI UTAMA
-- ===================================================================
-- Menghubungkan fungsi onPlayerAdded dan onPlayerRemoving ke event Roblox
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

print("GameManager dengan Speedrun (tanpa cancel) berhasil dimuat!")