local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Pengaturan jeda awal & step
local JEDA_AWAL_DETIK = 60      -- Jeda 60 detik setelah script dieksekusi sebelum mulai langkah 1
local JEDA_STEP_DETIK = 5       -- Jeda 5 detik di setiap perpindahan step
local OFFSET_Y_EXTRA = 2

-- Pengaturan navigasi panel
local NAMA_ROOT_GUI = "Chloeex"

-- Inventory & Auto Gift
local NAMA_TAB_INVENTORY = "INVENTORY"
local INDEX_TAB_INVENTORY_FALLBACK = 7
local TEKS_SECTION_GIFT = "AUTOMATION GIFT"
local TEKS_TOGGLE_GIFT = "AUTO GIFT 1 ENABLED"
local JEDA_INVENTORY_KE_GIFT = JEDA_STEP_DETIK
local JEDA_GIFT_KE_TOGGLE = JEDA_STEP_DETIK

local autoklikAktif = true
local siklusId = 0
local toggleBtn = nil

local function notif(judul, pesan)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = judul,
			Text = pesan,
			Duration = 5
		})
	end)
end

local function formatWaktu(detik)
	local sisa = math.max(0, math.floor(detik))
	local menit = math.floor(sisa / 60)
	local dtk = sisa % 60
	return string.format("%02d:%02d", menit, dtk)
end

local function setTeksTombol(teks)
	if toggleBtn and toggleBtn.Parent then
		toggleBtn.Text = teks
	end
end

local function setVisualTombolAktif(aktif)
	if not toggleBtn or not toggleBtn.Parent then return end
	if aktif then
		toggleBtn.BackgroundColor3 = Color3.fromRGB(28, 145, 72)
	else
		toggleBtn.BackgroundColor3 = Color3.fromRGB(185, 38, 38)
		toggleBtn.Text = "AUTOCLICK: OFF"
	end
end

local function findCI(parent, name)
	if not parent then return nil end
	local exact = parent:FindFirstChild(name)
	if exact then return exact end
	local lower = string.lower(name)
	for _, child in ipairs(parent:GetChildren()) do
		if string.lower(child.Name) == lower then
			return child
		end
	end
	return nil
end

local function isGuiChainVisible(guiObj)
	if not guiObj or not guiObj.Parent then return false end
	if not guiObj:IsA("GuiObject") then return false end
	if guiObj.AbsoluteSize.X <= 4 or guiObj.AbsoluteSize.Y <= 4 then return false end
	local cur = guiObj
	while cur and cur ~= playerGui do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		end
		if cur:IsA("ScreenGui") and not cur.Enabled then
			return false
		end
		cur = cur.Parent
	end
	return true
end

-- Scroll mentok ke bawah pada seluruh ScrollingFrame leluhur targetObj
local function scrollMentokKeBawah(targetObj)
	if not targetObj or not targetObj:IsA("GuiObject") then return end
	local scrolled = false
	local cur = targetObj.Parent
	while cur and cur ~= playerGui do
		if cur:IsA("ScrollingFrame") then
			local sf = cur
			local maxY = math.max(0, sf.CanvasSize.Y.Offset - sf.AbsoluteSize.Y)
			if sf.CanvasSize.Y.Scale > 0 and sf.Parent and sf.Parent:IsA("GuiObject") then
				local scaledCanvasY = sf.CanvasSize.Y.Scale * sf.Parent.AbsoluteSize.Y + sf.CanvasSize.Y.Offset
				maxY = math.max(0, scaledCanvasY - sf.AbsoluteSize.Y)
			end
			if maxY > 0 then
				sf.CanvasPosition = Vector2.new(sf.CanvasPosition.X, maxY)
				scrolled = true
			end
		end
		cur = cur.Parent
	end
	if scrolled then
		task.wait(0.25)
	end
end

local function isWithinScreenBounds(x, y)
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local insetTop = GuiService:GetGuiInset().Y
	return x >= 2 and x <= (vp.X - 2) and y >= (insetTop + 2) and y <= (vp.Y + insetTop - 2)
end

local function simulateTapOnScreen(btn)
	if not btn or not isGuiChainVisible(btn) then return end

	local pos = btn.AbsolutePosition
	local size = btn.AbsoluteSize
	if size.X <= 4 or size.Y <= 4 then return end

	local insetTop = GuiService:GetGuiInset().Y
	local centerX = pos.X + (size.X / 2)
	local centerY = pos.Y + (size.Y / 2) + insetTop + OFFSET_Y_EXTRA

	if not isWithinScreenBounds(centerX, centerY) then
		return
	end

	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(centerX, centerY, 0, true, game, 1)
		task.wait(0.06)
		VirtualInputManager:SendMouseButtonEvent(centerX, centerY, 0, false, game, 1)
	end)
end

local function clickButton(btn, opsi)
	if not btn or not isGuiChainVisible(btn) then return end
	if opsi and opsi.scrollBawah then
		scrollMentokKeBawah(btn)
		if not isGuiChainVisible(btn) then return end
	end

	local firedSignal = false
	local events = { "MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "Activated" }
	for _, eventName in ipairs(events) do
		local signal = btn[eventName]
		if signal then
			if getconnections then
				for _, conn in ipairs(getconnections(signal)) do
					pcall(function()
						conn:Fire()
						firedSignal = true
					end)
				end
			end
			if firesignal then
				pcall(function()
					firesignal(signal)
					firedSignal = true
				end)
			end
		end
	end

	simulateTapOnScreen(btn)
	if not firedSignal then
		task.wait(0.05)
	end
end

local function getMainPanel()
	local chloeex = findCI(playerGui, NAMA_ROOT_GUI)
	if not chloeex then return nil end
	local holder = findCI(chloeex, "DropShadowHolder")
	local shadow = holder and findCI(holder, "DropShadow")
	return shadow and findCI(shadow, "Main")
end

local function getFullscreenButton(main)
	local top = main and findCI(main, "Top")
	return top and findCI(top, "FULLSCREEN")
end

local function cariTabByNamaAtauIndex(main, namaTarget, indexFallback)
	local layersTab = main and findCI(main, "LayersTab")
	if not layersTab then return nil end

	local listTab = {}
	for _, desc in ipairs(layersTab:GetDescendants()) do
		if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc ~= toggleBtn then
			table.insert(listTab, desc)
			if desc:IsA("TextButton") and string.find(string.upper(tostring(desc.Text or "")), string.upper(namaTarget), 1, true) then
				return desc
			end
			for _, lbl in ipairs(desc:GetDescendants()) do
				if (lbl:IsA("TextLabel") or lbl:IsA("TextButton")) and string.find(string.upper(tostring(lbl.Text or "")), string.upper(namaTarget), 1, true) then
					return desc
				end
			end
		end
	end

	table.sort(listTab, function(a, b)
		if math.abs(a.AbsolutePosition.Y - b.AbsolutePosition.Y) > 8 then
			return a.AbsolutePosition.Y < b.AbsolutePosition.Y
		end
		return a.AbsolutePosition.X < b.AbsolutePosition.X
	end)

	return listTab[indexFallback]
end

local function getActiveScrolLayersDenganTeks(main, teksCari, indexFallback)
	local layers = main and findCI(main, "Layers")
	local layersReal = layers and findCI(layers, "LayersReal")
	local layersFolder = layersReal and findCI(layersReal, "LayersFolder")
	if not layersFolder then return nil end

	for _, child in ipairs(layersFolder:GetChildren()) do
		if string.lower(child.Name) == "scrollayers" and child:IsA("GuiObject") then
			if child.Visible and child.AbsoluteSize.X > 4 and child.AbsoluteSize.Y > 4 then
				for _, desc in ipairs(child:GetDescendants()) do
					if (desc:IsA("TextLabel") or desc:IsA("TextButton")) then
						if string.find(string.upper(tostring(desc.Text or "")), string.upper(teksCari), 1, true) then
							return child
						end
					end
				end
			end
		end
	end

	local scrolls = {}
	for _, c in ipairs(layersFolder:GetChildren()) do
		if string.lower(c.Name) == "scrollayers" then
			table.insert(scrolls, c)
		end
	end
	return scrolls[indexFallback]
end

local function cariSectionByTeks(scroll, teksSection)
	if not scroll then return nil, nil end
	for _, desc in ipairs(scroll:GetDescendants()) do
		if desc:IsA("TextLabel") or desc:IsA("TextButton") then
			local txt = string.upper(tostring(desc.Text or ""))
			if string.find(txt, string.upper(teksSection), 1, true) then
				local cur = desc
				while cur and cur ~= scroll do
					if string.lower(cur.Name) == "section" and isGuiChainVisible(cur) then
						local secReal = findCI(cur, "SectionReal")
						local secBtn = secReal and findCI(secReal, "SectionButton")
						if secBtn and isGuiChainVisible(secBtn) then
							return cur, secBtn
						end
					end
					cur = cur.Parent
				end
			end
		end
	end
	return nil, nil
end

local function cariTombolToggleByTeks(sectionObj, teksToggle)
	if not sectionObj then return nil end
	for _, desc in ipairs(sectionObj:GetDescendants()) do
		if desc:IsA("TextLabel") or desc:IsA("TextButton") then
			local txt = string.upper(tostring(desc.Text or ""))
			if string.find(txt, string.upper(teksToggle), 1, true) then
				local row = desc.Parent
				local bestBtn = nil
				for _ = 1, 4 do
					if not row or row == sectionObj then break end
					for _, child in ipairs(row:GetDescendants()) do
						if (child:IsA("TextButton") or child:IsA("ImageButton")) and isGuiChainVisible(child) then
							if not bestBtn or child.AbsolutePosition.X > bestBtn.AbsolutePosition.X then
								bestBtn = child
							end
						end
					end
					if bestBtn then
						return bestBtn
					end
					row = row.Parent
				end
			end
		end
	end
	return nil
end

local function tungguAman(detik, idSaatIni, onTick)
	local sisa = detik
	while sisa > 0 do
		if not autoklikAktif or siklusId ~= idSaatIni then
			return false
		end
		if onTick then
			onTick(sisa)
		end
		local langkah = math.min(1, sisa)
		task.wait(langkah)
		sisa -= langkah
	end
	return autoklikAktif and (siklusId == idSaatIni)
end

local function jalankanAlurGift(idSaatIni)
	local okAwal = tungguAman(JEDA_AWAL_DETIK, idSaatIni, function(sisa)
		setTeksTombol(string.format("ON | Awal -> %s", formatWaktu(sisa)))
	end)
	if not okAwal then return end

	-- 1/4 Maximize
	setTeksTombol("ON | 1/4 Maximize...")
	local main = getMainPanel()
	local fsBtn = getFullscreenButton(main)
	if fsBtn then
		clickButton(fsBtn)
	end
	local okStep0 = tungguAman(JEDA_STEP_DETIK, idSaatIni, function(sisa)
		setTeksTombol(string.format("ON | 2/4 Inv (%ds)", sisa))
	end)
	if not okStep0 then return end

	-- 2/4 Buka menu INVENTORY
	setTeksTombol("ON | 2/4 Inventory...")
	main = getMainPanel()
	local tabInv = cariTabByNamaAtauIndex(main, NAMA_TAB_INVENTORY, INDEX_TAB_INVENTORY_FALLBACK)
	if tabInv then
		clickButton(tabInv)
	end
	local ok1 = tungguAman(JEDA_INVENTORY_KE_GIFT, idSaatIni, function(sisa)
		setTeksTombol(string.format("ON | 3/4 Gift (%ds)", sisa))
	end)
	if not ok1 then return end

	-- 3/4 Buka section AUTOMATION GIFT
	setTeksTombol("ON | 3/4 Buka Gift...")
	main = getMainPanel()
	local scrollInv = getActiveScrolLayersDenganTeks(main, TEKS_SECTION_GIFT, INDEX_TAB_INVENTORY_FALLBACK)
	local sectionGift, secGiftBtn = cariSectionByTeks(scrollInv, TEKS_SECTION_GIFT)
	if secGiftBtn then
		clickButton(secGiftBtn)
	end
	local ok2 = tungguAman(JEDA_GIFT_KE_TOGGLE, idSaatIni, function(sisa)
		setTeksTombol(string.format("ON | 4/4 Toggle (%ds)", sisa))
	end)
	if not ok2 then return end

	-- 4/4 Scroll mentok ke bawah & aktifkan toggle AUTO GIFT 1 ENABLED
	setTeksTombol("ON | 4/4 Scroll & Toggle...")
	local toggleGiftBtn = cariTombolToggleByTeks(sectionGift, TEKS_TOGGLE_GIFT)
	if toggleGiftBtn then
		scrollMentokKeBawah(toggleGiftBtn)
		clickButton(toggleGiftBtn, { scrollBawah = true })
	end

	if autoklikAktif and siklusId == idSaatIni then
		setTeksTombol("ON | SELESAI (AUTO GIFT)")
		notif("SELESAI", "Rangkaian Maximize -> Auto Gift 1 Enabled selesai.")
	end
end

local function mulaiSiklusBaru()
	siklusId += 1
	local idBaru = siklusId
	setVisualTombolAktif(true)
	setTeksTombol(string.format("ON | Awal -> %s", formatWaktu(JEDA_AWAL_DETIK)))
	notif("AUTOCLICK AKTIF", string.format("Jeda awal %ds, jeda per step %ds.", JEDA_AWAL_DETIK, JEDA_STEP_DETIK))
	task.spawn(function()
		jalankanAlurGift(idBaru)
	end)
end

local function buatTombolGui()
	local namaGui = "AutoStartStopGui"
	local lama = playerGui:FindFirstChild(namaGui)
	if lama then lama:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = namaGui
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local lebarBtn = 235
	local btn = Instance.new("TextButton")
	btn.Name = "ToggleAutoclick"
	btn.Size = UDim2.new(0, lebarBtn, 0, 44)
	btn.Position = UDim2.new(0.5, -(lebarBtn / 2), 0, 14)
	btn.BackgroundColor3 = Color3.fromRGB(28, 145, 72)
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Text = string.format("ON | Awal -> %s", formatWaktu(JEDA_AWAL_DETIK))
	btn.Active = true
	btn.Draggable = true
	btn.Parent = screenGui
	toggleBtn = btn

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

	btn.MouseButton1Click:Connect(function()
		autoklikAktif = not autoklikAktif
		if autoklikAktif then
			mulaiSiklusBaru()
		else
			siklusId += 1
			setVisualTombolAktif(false)
			notif("AUTOCLICK MATI", "Siklus autoklik dihentikan.")
		end
	end)
end

buatTombolGui()
mulaiSiklusBaru()
