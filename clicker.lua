local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local TEXT_START = "Start"
local TEXT_STOP = "Stop"
local JEDA_STOP_DETIK = 17 * 60 -- 17 menit (1020 detik)
local JEDA_ULANG_DETIK = 5     -- 5 detik setelah klik Stop sebelum Start lagi
local OFFSET_Y_EXTRA = 2

local autoklikAktif = false
local siklusId = 0

local function notif(judul, pesan)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = judul,
			Text = pesan,
			Duration = 5
		})
	end)
end

local function findButtonByText(targetText)
	for _, obj in ipairs(playerGui:GetDescendants()) do
		if obj:IsA("TextButton") then
			local btnText = tostring(obj.Text or "")
			if string.find(string.lower(btnText), string.lower(targetText), 1, true) then
				return obj
			end
		end
	end
	return nil
end

local function simulateTapOnScreen(btn)
	local pos = btn.AbsolutePosition
	local size = btn.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then return end

	local insetTop = GuiService:GetGuiInset().Y
	local centerX = pos.X + (size.X / 2)
	local centerY = pos.Y + (size.Y / 2) + insetTop + OFFSET_Y_EXTRA

	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(centerX, centerY, 0, true, game, 1)
		task.wait(0.05)
		VirtualInputManager:SendMouseButtonEvent(centerX, centerY, 0, false, game, 1)
	end)
end

local function clickButton(btn)
	local events = { "MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "Activated" }
	for _, eventName in ipairs(events) do
		local signal = btn[eventName]
		if signal then
			if getconnections then
				for _, conn in ipairs(getconnections(signal)) do
					pcall(function() conn:Fire() end)
				end
			end
			if firesignal then
				pcall(function() firesignal(signal) end)
			end
		end
	end
	simulateTapOnScreen(btn)
end

-- Tunggu detik demi detik agar bisa langsung batal saat tombol GUI dimatikan
local function tungguAman(detik, idSaatIni)
	local sisa = detik
	while sisa > 0 do
		if not autoklikAktif or siklusId ~= idSaatIni then
			return false
		end
		local langkah = math.min(1, sisa)
		task.wait(langkah)
		sisa -= langkah
	end
	return autoklikAktif and (siklusId == idSaatIni)
end

-- Tunggu hingga tombol dengan teks tertentu muncul lalu klik
local function tungguDanKlik(teksTarget, idSaatIni, labelStatus)
	local sudahInfo = false
	while autoklikAktif and siklusId == idSaatIni do
		local btn = findButtonByText(teksTarget)
		if btn then
			clickButton(btn)
			return true
		end
		if not sudahInfo then
			notif("MENUNGGU TOMBOL", "Mencari '" .. teksTarget .. "' (" .. labelStatus .. ")")
			sudahInfo = true
		end
		task.wait(1)
	end
	return false
end

local function jalankanSiklus(idSaatIni)
	while autoklikAktif and siklusId == idSaatIni do
		-- 1. Klik Start
		if not tungguDanKlik(TEXT_START, idSaatIni, "mulai siklus") then break end
		notif("START DIKLIK", "Jeda 17 menit sebelum klik Stop.")

		-- 2. Jeda 17 menit
		if not tungguAman(JEDA_STOP_DETIK, idSaatIni) then break end

		-- 3. Klik Stop
		if not tungguDanKlik(TEXT_STOP, idSaatIni, "hentikan sementara") then break end
		notif("STOP DIKLIK", "Klik Start lagi dalam 5 detik.")

		-- 4. Jeda 5 detik lalu ulangi ke Start
		if not tungguAman(JEDA_ULANG_DETIK, idSaatIni) then break end
	end
end

-- Membuat tombol GUI ON/OFF di layar Android
local function buatTombolGui()
	local namaGui = "AutoStartStopGui"
	local lama = playerGui:FindFirstChild(namaGui)
	if lama then lama:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = namaGui
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "ToggleAutoclick"
	toggleBtn.Size = UDim2.new(0, 150, 0, 42)
	toggleBtn.Position = UDim2.new(0, 20, 0.5, -21)
	toggleBtn.BackgroundColor3 = Color3.fromRGB(185, 38, 38)
	toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleBtn.Font = Enum.Font.GothamBold
	toggleBtn.TextSize = 14
	toggleBtn.Text = "AUTOCLICK: OFF"
	toggleBtn.Active = true
	toggleBtn.Draggable = true
	toggleBtn.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = toggleBtn

	toggleBtn.MouseButton1Click:Connect(function()
		autoklikAktif = not autoklikAktif
		if autoklikAktif then
			siklusId += 1
			local idBaru = siklusId
			toggleBtn.Text = "AUTOCLICK: ON"
			toggleBtn.BackgroundColor3 = Color3.fromRGB(28, 145, 72)
			notif("AUTOCLICK AKTIF", "Siklus Start -> 17m -> Stop -> 5s dimulai.")
			task.spawn(function()
				jalankanSiklus(idBaru)
			end)
		else
			siklusId += 1
			toggleBtn.Text = "AUTOCLICK: OFF"
			toggleBtn.BackgroundColor3 = Color3.fromRGB(185, 38, 38)
			notif("AUTOCLICK MATI", "Siklus autoklik dihentikan.")
		end
	end)
end

buatTombolGui()
notif("GUI SIAP", "Tekan tombol AUTOCLICK: OFF di layar untuk mengaktifkan.")