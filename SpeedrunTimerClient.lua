-- LocalScript di StarterGui/SpeedrunGui
local gui = script.Parent
local label = gui:WaitForChild("TimeLabel")
local remote = game.ReplicatedStorage:WaitForChild("SpeedrunTimerEvent")
local RunService = game:GetService("RunService")

local running = false
local startTime = 0

-- Sembunyikan GUI saat pertama kali
gui.Enabled = false

-- Fungsi format waktu: HH:MM:SS.ss (DIUBAH)
local function formatTime(totalSeconds)
	local hours = math.floor(totalSeconds / 3600)
	local minutes = math.floor((totalSeconds % 3600) / 60)
	local seconds = math.floor(totalSeconds % 60)

	local centiseconds = math.floor((totalSeconds * 100) % 100) 


	return string.format("%02d:%02d:%02d.%02d", hours, minutes, seconds, centiseconds)
end

-- Update timer setiap frame
RunService.RenderStepped:Connect(function()
	if running then
		local elapsed = tick() - startTime
		label.Text = formatTime(elapsed)
	end
end)

-- Terima event dari server
remote.OnClientEvent:Connect(function(action, data)
	if action == "start" then
		startTime = tick()
		running = true
		gui.Enabled = true
		label.Text = "00:00:00.00" 
		label.TextColor3 = Color3.new(1, 1, 1) -- Putih saat running

	elseif action == "finish" then
		running = false
		local milliseconds = data
		local seconds = milliseconds / 1000
		label.Text = formatTime(seconds) 
		label.TextColor3 = Color3.new(0, 1, 0) -- Hijau saat finish
		task.wait(5) -- Tampilkan hasil 5 detik
		gui.Enabled = false

	elseif action == "cancel" then
		running = false
		label.TextColor3 = Color3.new(1, 0, 0) -- Merah saat cancel
		label.Text = "? Dibatalkan" 
		task.wait(2)
		gui.Enabled = false
	end
end)

print("Speedrun Timer Client berhasil dimuat!")