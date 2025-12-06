local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local showStageEvent = ReplicatedStorage:WaitForChild("ShowStageAnnounce")
-- (DIUBAH) Mengambil referensi ke kedua label
local titleLabel = script.Parent:WaitForChild("TitleLabel")
local descriptionLabel = script.Parent:WaitForChild("DescriptionLabel")

-- Info animasi (kita akan gunakan ini untuk keduanya)
local tweenInfo = TweenInfo.new(0.5)

-- (DIUBAH) Fungsi ini sekarang menerima 'title' dan 'description' (deskripsi bersifat opsional)
local function showAnnouncement(title, description)

	-- Selalu tampilkan Judul
	titleLabel.Text = title
	titleLabel.Visible = true
	titleLabel.TextTransparency = 1

	-- Cek apakah server mengirimkan teks deskripsi
	if description then
		descriptionLabel.Text = description
		descriptionLabel.Visible = true
		descriptionLabel.TextTransparency = 1
	else
		-- Jika tidak ada deskripsi (misalnya untuk Stage 1), pastikan label deskripsi tersembunyi
		descriptionLabel.Text = ""
		descriptionLabel.Visible = false
	end

	-- Animasi Fade In (dari pudar ke jelas)
	local fadeInTitle = TweenService:Create(titleLabel, tweenInfo, {TextTransparency = 0})
	local fadeInDesc = TweenService:Create(descriptionLabel, tweenInfo, {TextTransparency = 0})

	fadeInTitle:Play()
	if description then fadeInDesc:Play() end -- Hanya jalankan animasi jika ada deskripsi

	task.wait(3.5) -- Teks akan tampil selama 2.5 detik (sedikit lebih lama)

	-- Animasi Fade Out (dari jelas ke pudar)
	local fadeOutTitle = TweenService:Create(titleLabel, tweenInfo, {TextTransparency = 1})
	local fadeOutDesc = TweenService:Create(descriptionLabel, tweenInfo, {TextTransparency = 1})

	fadeOutTitle:Play()
	if description then fadeOutDesc:Play() end -- Hanya jalankan animasi jika ada deskripsi
end

showStageEvent.OnClientEvent:Connect(showAnnouncement)