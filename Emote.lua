local replica = game:GetService('ReplicatedStorage')
local player = game.Players.LocalPlayer
local chara = player.Character or player.CharacterAdded:Wait()
local animations = replica:WaitForChild('Animasi')
local scframe = script.Parent:WaitForChild('List')
local emoteButton = script.Parent:WaitForChild('Emote')
local animt = nil

-- Set initial visibility
scframe.Visible = false

-- OPSI 1: Gunakan button yang sudah ada sebagai template
-- Ambil salah satu button yang sudah ada sebagai template
local template = scframe:FindFirstChild("Animation1") or scframe:FindFirstChild("Animation2")
if template then
	template.Parent = nil -- Hapus dari parent untuk dijadikan template
end

-- Hapus semua button yang ada (bersihkan list)
for _, child in pairs(scframe:GetChildren()) do
	if child:IsA("GuiButton") then
		child:Destroy()
	end
end

-- OTOMATIS membuat button untuk SEMUA animasi yang ada
for _, animObj in pairs(animations:GetChildren()) do
	if animObj:IsA("Animation") then -- Pastikan itu adalah Animation object
		local newButton

		if template then
			-- Gunakan template jika ada
			newButton = template:Clone()
		else
			-- Buat button baru jika tidak ada template
			newButton = Instance.new("TextButton")
			newButton.Size = UDim2.new(1, -10, 0, 30)
			newButton.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
			newButton.TextColor3 = Color3.fromRGB(255, 255, 255)
			newButton.Font = Enum.Font.Gotham
			newButton.TextSize = 14
		end

		newButton.Parent = scframe
		newButton.Text = animObj.Name
		newButton.Name = animObj.Name

		-- Connect click event
		newButton.MouseButton1Click:Connect(function()
			print("Animation button clicked:", animObj.Name)
			if animt then
				animt:Stop()
				animt = nil
				print("Animation stopped")
			else
				animt = chara:WaitForChild('Humanoid').Animator:LoadAnimation(animObj)
				animt.Looped = true
				animt.Priority = Enum.AnimationPriority.Action
				animt:Play()
				print("Animation played:", animObj.Name)
			end
		end)
	end
end

-- Event untuk toggle visibility list emote
emoteButton.MouseButton1Click:Connect(function()
	print("Emote button clicked!")
	scframe.Visible = not scframe.Visible
	print("List visibility:", scframe.Visible)
end)