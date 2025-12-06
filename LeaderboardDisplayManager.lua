-- ===================================================================
--          SKRIP MANAJER TAMPILAN 5 LEADERBOARD (DENGAN SPEEDRUN)
-- ===================================================================
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local Workspace = game:GetService("Workspace")

-- Variabel untuk papan leaderboard
local allTimeCrownBoard = Workspace:WaitForChild("AllTimeCrownBoard")
local allTimeDeadBoard = Workspace:WaitForChild("AllTimeDeadBoard")
local serverCrownBoard = Workspace:WaitForChild("ServerCrownBoard")
local serverDeadBoard = Workspace:WaitForChild("ServerDeadBoard")
local speedrunBoard = Workspace:WaitForChild("SpeedrunBoard") -- BARU!

-- DataStore untuk data sepanjang masa (NAMA HARUS SAMA DENGAN GAME MANAGER!)
local allTimeCrownsStore = DataStoreService:GetOrderedDataStore("CrownsData_v2")
local allTimeDeathsStore = DataStoreService:GetOrderedDataStore("DeathsData_v2")
local speedrunStore = DataStoreService:GetOrderedDataStore("SpeedrunData_v1") -- BARU!

-- Cache untuk nama pemain agar tidak perlu fetch berulang kali
local nameCache = {}

-- Fungsi untuk mendapatkan nama pemain dengan cache
local function getPlayerName(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end

	local success, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)

	if success and name then
		nameCache[userId] = name
		return name
	else
		return "Player " .. userId -- Fallback jika gagal
	end
end

-- BARU: Fungsi untuk mengkonversi milidetik ke format HH:MM:SS.mmm
local function formatTime(milliseconds)
	local totalSeconds = milliseconds / 1000
	local hours = math.floor(totalSeconds / 3600)
	local minutes = math.floor((totalSeconds % 3600) / 60)
	local seconds = math.floor(totalSeconds % 60)
	local ms = milliseconds % 1000

	return string.format("%02d:%02d:%02d.%03d", hours, minutes, seconds, ms)
end

-- Fungsi template untuk memperbarui papan leaderboard
local function updateBoard(boardModel, playerData, isSpeedrun)
	local success = pcall(function()
		local namesFrame = boardModel.ScoreBlock.SurfaceGui.Names
		local photosFrame = boardModel.ScoreBlock.SurfaceGui.Photos
		local scoreFrame = boardModel.ScoreBlock.SurfaceGui.Score

		for i = 1, 10 do
			local nameLabel = namesFrame:FindFirstChild("Name" .. i)
			local photoLabel = photosFrame:FindFirstChild("Photo" .. i)
			local scoreLabel = scoreFrame:FindFirstChild("Score" .. i)

			if playerData[i] then
				local data = playerData[i]
				nameLabel.Text = i .. ". " .. data.name

				-- Coba ambil foto dengan error handling
				local photoSuccess, photoUrl = pcall(function()
					return Players:GetUserThumbnailAsync(data.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
				end)

				if photoSuccess then
					photoLabel.Image = photoUrl
				else
					photoLabel.Image = "" -- Kosong jika gagal
				end

				-- BARU: Format waktu untuk speedrun, angka biasa untuk yang lain
				if isSpeedrun then
					scoreLabel.Text = formatTime(data.score)
				else
					scoreLabel.Text = tostring(data.score)
				end

				nameLabel.Visible, photoLabel.Visible, scoreLabel.Visible = true, true, true
			else
				nameLabel.Visible, photoLabel.Visible, scoreLabel.Visible = false, false, false
			end
		end
	end)

	if not success then
		warn("Failed to update board: " .. boardModel.Name)
	end
end

-- Fungsi untuk mengupdate leaderboard server
local function updateServerBoards()
	-- Kumpulkan data crown server
	local serverCrownData = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.leaderstats and player.leaderstats.Crown then
			table.insert(serverCrownData, {
				name = player.Name,
				score = player.leaderstats.Crown.Value, 
				userId = player.UserId
			})
		end
	end
	table.sort(serverCrownData, function(a, b) return a.score > b.score end)
	updateBoard(serverCrownBoard, serverCrownData, false)

	-- Kumpulkan data dead server
	local serverDeadData = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.leaderstats and player.leaderstats.Dead then
			table.insert(serverDeadData, {
				name = player.Name,
				score = player.leaderstats.Dead.Value, 
				userId = player.UserId
			})
		end
	end
	table.sort(serverDeadData, function(a, b) return a.score > b.score end)
	updateBoard(serverDeadBoard, serverDeadData, false)
end

-- Fungsi untuk mengupdate leaderboard sepanjang masa
local function updateAllTimeBoards()
	-- Ambil data crown sepanjang masa
	local allTimeCrownData = {}
	local success1 = pcall(function()
		local pages = allTimeCrownsStore:GetSortedAsync(false, 10)
		local top10 = pages:GetCurrentPage()

		for rank, data in ipairs(top10) do
			local userId = tonumber(data.key)
			local name = getPlayerName(userId)
			table.insert(allTimeCrownData, {
				name = name, 
				score = data.value, 
				userId = userId
			})
		end
	end)

	if success1 then
		updateBoard(allTimeCrownBoard, allTimeCrownData, false)
	else
		warn("Failed to fetch all-time crown data")
	end

	-- Ambil data dead sepanjang masa
	local allTimeDeadData = {}
	local success2 = pcall(function()
		local pages = allTimeDeathsStore:GetSortedAsync(false, 10)
		local top10 = pages:GetCurrentPage()

		for rank, data in ipairs(top10) do
			local userId = tonumber(data.key)
			local name = getPlayerName(userId)
			table.insert(allTimeDeadData, {
				name = name, 
				score = data.value, 
				userId = userId
			})
		end
	end)

	if success2 then
		updateBoard(allTimeDeadBoard, allTimeDeadData, false)
	else
		warn("Failed to fetch all-time death data")
	end

	-- BARU: Ambil data speedrun terbaik (ascending = waktu tercepat di atas)
	local speedrunData = {}
	local success3 = pcall(function()
		local pages = speedrunStore:GetSortedAsync(true, 10) -- true = ascending (tercepat duluan)
		local top10 = pages:GetCurrentPage()

		for rank, data in ipairs(top10) do
			local userId = tonumber(data.key)
			local name = getPlayerName(userId)
			table.insert(speedrunData, {
				name = name, 
				score = data.value, -- dalam milidetik
				userId = userId
			})
		end
	end)

	if success3 then
		updateBoard(speedrunBoard, speedrunData, true) -- true = format speedrun
	else
		warn("Failed to fetch speedrun data")
	end
end

-- Fungsi utama update
local function updateAllLeaderboards()
	print("Updating leaderboards...")
	updateServerBoards()
	updateAllTimeBoards()
	print("Leaderboards updated!")
end

-- Update pertama kali saat script dimulai
task.spawn(updateAllLeaderboards)

-- Loop tak terbatas untuk terus memperbarui semua leaderboard
while true do
	task.wait(30) -- Update setiap 30 detik untuk mengurangi beban server
	pcall(updateAllLeaderboards)
end