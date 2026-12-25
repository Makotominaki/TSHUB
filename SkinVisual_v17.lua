-- SkinVisual: เปลี่ยนสกินแบบ Visual (เห็นเฉพาะเครื่องเรา) ไม่ยิง Remote ใดๆ
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Http = game:GetService("HttpService")
local lp = Players.LocalPlayer

local env = getgenv and getgenv() or _G
if env.SkinVisualStop then pcall(env.SkinVisualStop) end
pcall(function() RunService:UnbindFromRenderStep("SkinVisual") end)
for _, root in ipairs({ lp:FindFirstChild("PlayerGui"), lp.Character }) do
	for _, d in ipairs(root:GetDescendants()) do
		if d.Name == "SkinVisualGui" or d.Name:sub(1, 3) == "SV_" then d:Destroy() end
	end
end
local conns, alive = {}, true
local function on(sig, fn) table.insert(conns, sig:Connect(fn)) end

---------------------------------------------------------------- รายการสกิน
local DB = { Knife = {}, Gun = {}, Pet = {}, Effect = {} }
local ORDER = { "Knife", "Gun", "Pet", "Effect" }
local TH = { Knife = "มีด", Gun = "ปืน", Pet = "สัตว์เลี้ยง", Effect = "เอฟเฟค" }

local function path(...)
	local o = RS
	for _, n in ipairs({ ... }) do o = o and o:FindFirstChild(n) end
	return o
end
local seen = {}
local function add(cat, obj, tier)
	local key = cat .. "/" .. obj.Name
	if seen[key] then return end
	seen[key] = true
	table.insert(DB[cat], { name = obj.Name, tier = tier or "", obj = obj, cat = cat })
end
local function scanTools(root, cat)
	if not root then return end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("Tool") and d:FindFirstChild("Handle") then add(cat, d, d.Parent.Name) end
	end
end
scanTools(path("MMAssets", "Knife"), "Knife")
scanTools(path("MMSkins", "KnifeSkins"), "Knife")
scanTools(path("MMAssets", "Gun"), "Gun")
scanTools(path("MMSkins", "GunSkins"), "Gun")
local pets = path("MMPets")
if pets then
	for _, tier in ipairs(pets:GetChildren()) do
		for _, m in ipairs(tier:GetChildren()) do
			if m:IsA("Model") then add("Pet", m, tier.Name) end
		end
	end
end
for _, root in ipairs({ path("MMAssets", "VFX", "Aura"), path("MMSkins", "Auras") }) do
	for _, a in ipairs(root:GetChildren()) do add("Effect", a, "Aura") end
end
for _, c in ipairs(ORDER) do
	table.sort(DB[c], function(a, b) return a.tier .. a.name < b.tier .. b.name end)
end
local function find(cat, name)
	for _, e in ipairs(DB[cat]) do if e.name == name then return e end end
end

---------------------------------------------------------------- บันทึกค่า
local FILE = "skinvisual_100578717718820.json"
local save = { sel = {}, fx = {}, back = {}, petNames = {}, petRot = {}, adj = {}, iconCam = {},
	pose = {}, presets = {}, auto = {}, shop = {}, iconRel = {}, rate = {} }
pcall(function()
	if isfile and isfile(FILE) then
		for k, v in pairs(Http:JSONDecode(readfile(FILE))) do save[k] = v end
	end
end)
local function store() pcall(function() writefile(FILE, Http:JSONEncode(save)) end) end

---------------------------------------------------------------- เอฟเฟคในร้านค้า
-- ไอคอนของร้านค้า (ค่าเริ่มต้น) + ที่อ่านเจอจาก ShopGui จะบันทึกลง save.shop ไม่ต้องโหลดใหม่
local FXICON = {
	allforone = 110931614049930, clown = 104577267937420, frost = 89691671867422, glitch = 124956771815492,
	love = 84282278674700, pumpkinwraith = 107243256975986, rainbow = 70714095706642, xmasglitch = 107771630777703,
}
local function norm(n)
	return (n:lower():gsub("^vfx", ""):gsub("aura", ""):gsub("line$", ""):gsub("[^%a]", ""))
end
local function shopIcon(name)
	local key = norm(name)
	return save.shop[key] or (FXICON[key] and ("rbxassetid://" .. FXICON[key])) or ""
end
local function learnShop()
	local shop = lp:FindFirstChild("PlayerGui") and lp.PlayerGui:FindFirstChild("ShopGui")
	shop = shop and shop:FindFirstChild("VFX Shop", true)
	if not shop then return false end
	local changed = false
	for _, d in ipairs(shop:GetDescendants()) do
		if d.Name == "iconVFX" and (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
			local key = norm(d.Parent.Name)
			if key ~= "" and save.shop[key] ~= d.Image then
				save.shop[key] = d.Image
				changed = true
			end
		end
	end
	if changed then store() end
	return changed
end
local allFx = DB.Effect
local function filterFx()
	local list, used = {}, {}
	for _, e in ipairs(allFx) do
		local key = norm(e.name)
		if not used[key] and shopIcon(e.name) ~= "" then
			used[key] = true
			table.insert(list, e)
		end
	end
	DB.Effect = list
end
learnShop()
filterFx()

---------------------------------------------------------------- สร้างโมเดล
local function parts(o)
	local t = {}
	if o:IsA("BasePart") then t[1] = o end
	for _, d in ipairs(o:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(t, d) end
	end
	return t
end
local function strip(o)
	for _, d in ipairs(o:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") then d:Destroy() end
	end
end
local function harmless(p)
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
end
local function weldLoose(root, list)
	local linked = { [root] = true }
	for _, p in ipairs(root:GetConnectedParts(true)) do linked[p] = true end
	for _, p in ipairs(list) do
		if not linked[p] then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, p, p
		end
	end
end
local function cloneWeapon(entry)
	local src = entry.obj:Clone()
	strip(src)
	local m = Instance.new("Model")
	m.Name = "SV_" .. entry.name
	for _, c in ipairs(src:GetChildren()) do
		if not c:IsA("Animation") and c.Name ~= "Animation" then c.Parent = m end
	end
	local grip = src.Grip
	src:Destroy()
	local h = m:FindFirstChild("Handle")
	m.PrimaryPart = h
	return m, h, grip
end
local function attach(m, h, part0, c0, c1)
	for _, p in ipairs(parts(m)) do harmless(p) end
	-- ย้ายทุกชิ้นไปพร้อมกัน ไม่ให้ชิ้นส่วนหลุดตำแหน่งจาก Handle
	local delta = (part0.CFrame * c0 * c1:Inverse()) * h.CFrame:Inverse()
	for _, p in ipairs(parts(m)) do p.CFrame = delta * p.CFrame end
	m.Parent = lp.Character
	weldLoose(h, parts(m))
	for _, p in ipairs(parts(m)) do p.Anchored = false end
	local w = Instance.new("Weld")
	w.Name, w.Part0, w.Part1, w.C0, w.C1 = "SV_Weld", part0, h, c0, c1
	w.Parent = h
	return w
end

---------------------------------------------------------------- เอฟเฟค
local FXCLASS = { "ParticleEmitter", "Trail", "Beam", "PointLight", "Fire", "Sparkles", "Smoke", "Attachment" }
---------------------------------------------------------------- ซ่อนของจริง
local hidden = {}
local function hide(o)
	for _, d in ipairs(o:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			hidden[d] = true
		elseif (d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")) and d.Enabled then
			hidden[d] = true
			d.Enabled = false
		elseif d:IsA("Decal") and d.Transparency < 1 then
			hidden[d] = d.Transparency
			d.Transparency = 1
		end
	end
end
local function restore(d, v)
	pcall(function()
		if d:IsA("BasePart") then d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then d.Transparency = v
		else d.Enabled = true end
	end)
end
local function unhideAll()
	for d, v in pairs(hidden) do restore(d, v) end
	hidden = {}
end

---------------------------------------------------------------- ท่าสะพาย (จำจากผู้เล่นจริง)
local function meshKey(h)
	if h:IsA("MeshPart") then return h.MeshId end
	local m = h:FindFirstChildWhichIsA("DataModelMesh")
	return (m and m:IsA("FileMesh") or m and m:IsA("SpecialMesh")) and m.MeshId or h.Name
end
local function backInfo(model)
	local h = model:FindFirstChild("Handle")
	if not h then return end
	local w = h:FindFirstChildWhichIsA("Weld")
	if not w or not w.Part0 or not w.Part1 then return end
	local body = w.Part0 == h and w.Part1 or w.Part0
	return h, body, body.CFrame:ToObjectSpace(h.CFrame)
end
local function learn()
	for _, pl in ipairs(Players:GetPlayers()) do
		for _, kind in ipairs({ "Knife", "Gun" }) do
			local m = pl.Character and pl.Character:FindFirstChild("MM_Back_" .. kind)
			if m then
				local h, body, rel = backInfo(m)
				if h then save.back[meshKey(h)] = { body.Name, { rel:GetComponents() } } end
			end
		end
	end
	store()
end

---------------------------------------------------------------- ค่าท่าสะพายจากเกม
local function cf(t) return CFrame.new(table.unpack(t)) end
-- ค่าจริงที่วัดจาก dump แยกตาม MeshId (ตำแหน่ง + เมทริกซ์การหมุน)
local EXACT = {
	["133180012293182"] = { -0.322, 0, 0.678, 0, -0.574, 0.819, 0, 0.819, 0.574, -1, 0, 0 }, -- Phoenix_Scythe
	["107950505937778"] = { -0.3, 0, 0.62, 0, -0.574, -0.819, 0, 0.819, -0.574, 1, 0, 0 }, -- 7Knife
	["94300535556556"] = { -0.273, 0, 0.587, 0, -0.574, -0.819, 0, 0.819, -0.574, 1, 0, 0 }, -- Dragon_Scythe
	["75261111502320"] = { 0.833, -0.655, 0.383, -1, 0, 0, 0, -0.707, -0.707, 0, -0.707, 0.707 }, -- Revolver Amethyst
	["83140053411782"] = { 0.919, -0.874, 0.167, 0.984, -0.078, 0.159, -0.039, -0.972, -0.233, 0.173, 0.223, -0.959 }, -- Dragon_Crossbow
	["90094476149000"] = { 0.984, -0.749, -0.069, 0.151, -0.102, 0.983, -0.983, 0.091, 0.161, -0.106, -0.991, -0.087 }, -- DemonicGun
}
-- กฎที่ได้จากตัวอย่างใน dump: แกนยาวสุดและแกนบางสุดของโมเดลหันทิศเดียวกันเสมอ
-- มีด: แกนยาวเฉียง 35 องศาบนหลัง ด้านแบนแนบหลัง / ปืน: แกนยาวชี้ลง ด้านแบนแนบสะโพก
local BASE = {
	Knife = { tool = "KnifeTool", body = "UpperTorso", pos = Vector3.new(-0.3, 0, 0.65),
		long = Vector3.new(-0.574, 0.819, 0), thin = Vector3.new(0, 0, 1) },
	Gun = { tool = "GunTool", body = "LowerTorso", pos = Vector3.new(0.95, -0.65, 0.3),
		long = Vector3.new(0, -0.94, 0.34), thin = Vector3.new(1, 0, 0) },
}
-- กล่องครอบโมเดลในพิกัดของ Handle (ไม่นับ Aura และชิ้นที่มองไม่เห็น)
local function localBox(h)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local list = parts(h.Parent)
	for _, p in ipairs(list) do
		if p.Name ~= "Aura" and (p == h or p.Transparency < 1) then
			for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
				local c = h.CFrame:PointToObjectSpace(p.CFrame:PointToWorldSpace(p.Size * Vector3.new(x, y, z) / 2))
				lo, hi = lo:Min(c), hi:Max(c)
			end end end
		end
	end
	return hi - lo, (hi + lo) / 2
end
local function axes(size)
	local a = { { size.X, Vector3.xAxis }, { size.Y, Vector3.yAxis }, { size.Z, Vector3.zAxis } }
	table.sort(a, function(x, y) return x[1] > y[1] end)
	return a[1][2], a[3][2]
end
-- ปลายอาวุธคือด้านที่อยู่ไกลจากจุดจับ
-- ด้านที่กล้องไอคอนมอง (พิกัด Handle) ใช้ร่วมกันทั้งไอคอนและท่าสะพาย
local function iconFace(size)
	if size.X <= size.Y and size.X <= size.Z then return Vector3.xAxis end
	if size.Y <= size.Z then return Vector3.yAxis end
	return -Vector3.zAxis
end
local function tipSign(long, center, grip, classicHand)
	local d = (center - grip.Position):Dot(long)
	if math.abs(d) > 0.15 then return d > 0 and 1 or -1 end
	if classicHand then
		return grip:VectorToObjectSpace(long):Dot(classicHand) >= 0 and 1 or -1
	end
	return 1
end
-- แกนอ้างอิงของสกิน (พิกัด Handle): กึ่งกลาง + แกนยาว(ชี้ไปปลาย) + แกนบาง
-- ทุกสกินมีแกนชุดนี้ จึงย้ายท่าจากสกินหนึ่งไปอีกสกินได้
local function frameOf(base, h, grip)
	local size, center = localBox(h)
	local long = axes(size)
	local thin = iconFace(size) -- ด้านเดียวกับไอคอนหันออกจากตัว
	local classic = path("MMAssets", base.tool)
	local ch = classic and classic:FindFirstChild("Handle")
	local classicSign, tipHand = 1, nil
	if ch then
		local cs, cc = localBox(ch)
		local cl = axes(cs)
		classicSign = tipSign(cl, cc, classic.Grip)
		tipHand = classic.Grip:VectorToObjectSpace(cl * classicSign)
	end
	long = long * tipSign(long, center, grip, tipHand)
	return CFrame.fromMatrix(center, long, thin, long:Cross(thin)), classicSign
end
local function geometryPose(base, h, grip)
	local frame, classicSign = frameOf(base, h, grip)
	local tl, tt = (base.long * classicSign).Unit, base.thin
	local rot = CFrame.fromMatrix(Vector3.zero, tl, tt, tl:Cross(tt)) * frame.Rotation:Inverse()
	-- ให้กึ่งกลางโมเดล (ไม่ใช่จุดกำเนิด Handle) อยู่ตรงตำแหน่งสะพาย
	return CFrame.new(base.pos - rot:VectorToWorldSpace(frame.Position)) * rot
end
local function defaultRel(kind, h, grip)
	local base = BASE[kind]
	local exact = EXACT[meshKey(h):match("%d+") or ""]
	local rel = exact and cf(exact) or geometryPose(base, h, grip)
	-- พลิกหน้า-หลังทุกสกิน: หมุน 180 องศารอบแกนยาว ณ จุดสะพาย
	local flip = CFrame.new(base.pos) * CFrame.fromAxisAngle(base.long.Unit, math.pi) * CFrame.new(-base.pos)
	return flip * rel
end
-- ท่าฐานของสกิน: ท่าที่โหลดไว้ > (ถ้าไม่เคยปรับเอง) ท่าอัตโนมัติ > ค่าจากเกม
local function baseRel(kind, name, h, grip)
	local k = kind .. "/" .. name
	local p = save.pose[k] or (not save.adj[k] and save.auto[kind])
	if p then return cf(p) * frameOf(BASE[kind], h, grip):Inverse() end
	return defaultRel(kind, h, grip)
end
local function backPose(char, kind, h, grip, name)
	local base = BASE[kind]
	local body = char:FindFirstChild(base.body) or char:FindFirstChild("Torso")
	if not body then return end
	return body, baseRel(kind, name, h, grip)
end

---------------------------------------------------------------- ค่าปรับท่าต่อสกิน
-- adj = { x, y, z, rx, ry, rz, sx, sy, sz }  1-6 ตามแกนลำตัวรอบจุดสะพาย, 7-9 หมุนรอบตัวอาวุธเอง
local function adjusted(kind, name, rel, frame)
	local a = save.adj[kind .. "/" .. name]
	if not a then return rel end
	local pos = BASE[kind].pos
	local out = CFrame.new(pos + Vector3.new(a[1], a[2], a[3]))
		* CFrame.Angles(math.rad(a[4]), math.rad(a[5]), math.rad(a[6]))
		* CFrame.new(-pos) * rel
	if frame then
		out = out * frame * CFrame.Angles(math.rad(a[7] or 0), math.rad(a[8] or 0), math.rad(a[9] or 0)) * frame:Inverse()
	end
	return out
end

---------------------------------------------------------------- ใส่เอฟเฟคลงโมเดล
local function isFx(o)
	for _, cls in ipairs(FXCLASS) do
		if o:IsA(cls) then return true end
	end
	return false
end
-- ของจริง: อัตราปล่อยอนุภาคแปรตามรากที่สองของปริมาตร Part "Aura" (วัดจาก dump)
local function volume(p) return p.Size.X * p.Size.Y * p.Size.Z end
local function rateKey(e) return e.Name .. "|" .. e.Texture end
-- จำอัตราจริงจากอาวุธที่ใส่เอฟเฟคของจริง (ของเราหรือผู้เล่นอื่น)
local function learnFx()
	local changed = false
	for _, pl in ipairs(Players:GetPlayers()) do
		for _, d in ipairs(pl.Character and pl.Character:GetDescendants() or {}) do
			local host = d.Parent
			if d:IsA("ParticleEmitter") and host and host.Name == "Aura" and host:IsA("BasePart")
				and not (host.Parent and host.Parent.Name:sub(1, 3) == "SV_") and volume(host) > 0 then
				local k, key = d.Rate / math.sqrt(volume(host)), rateKey(d)
				if not save.rate[key] or math.abs(save.rate[key] - k) > k * 0.01 then
					save.rate[key], changed = k, true
				end
			end
		end
	end
	if changed then store() end
end
local function addFx(model, cat)
	local entry = save.fx[cat] and find("Effect", save.fx[cat])
	if not entry then return end
	local h = model.PrimaryPart or parts(model)[1]
	if not h then return end
	-- พื้นที่ก่อเอฟเฟค: Part "Aura" ของสกิน ถ้าไม่มีก็สร้างกล่องใสขนาดเท่าตัวอาวุธ
	local target = model:FindFirstChild("Aura", true)
	if not (target and target:IsA("BasePart")) then
		local size, center = localBox(h)
		target = Instance.new("Part")
		target.Name, target.Transparency = "SV_Fx", 1
		local long = axes(size) -- เผื่อขอบแบบ Aura ของเกม: ด้านยาว +0.5 ด้านอื่น +0.15
		target.Size = size + Vector3.one * 0.15 + Vector3.new(math.abs(long.X), math.abs(long.Y), math.abs(long.Z)) * 0.35
		target.CFrame = h.CFrame * CFrame.new(center)
		harmless(target)
		target.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = h, target, target
		target.Anchored = false
	end
	-- ปิดเอฟเฟคเดิมของสกินก่อนใส่อันใหม่
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ParticleEmitter") then d.Enabled = false end
	end
	-- โคลนทั้งก้อนแล้วค่อยย้าย: Beam/Trail ยังผูกกับ Attachment คู่เดิมครบ
	local src = entry.obj:Clone()
	strip(src)
	local host = src:IsA("BasePart") and src or src:FindFirstChildWhichIsA("BasePart", true)
	local ratio = host and target.Size / host.Size
	local move = {}
	for _, d in ipairs(src:GetDescendants()) do
		if isFx(d) and not isFx(d.Parent) then table.insert(move, d) end
	end
	for _, d in ipairs(move) do
		if ratio and d:IsA("Attachment") then d.Position = d.Position * ratio end
		local list = d:GetDescendants()
		table.insert(list, d)
		for _, x in ipairs(list) do
			if x:IsA("ParticleEmitter") then
				x.LockedToPart, x.Enabled = true, true -- เกาะตัวอาวุธ ไม่ฟุ้งตามหลัง
				local k, vol = save.rate[rateKey(x)], volume(target)
				x.Rate = k and k * math.sqrt(vol) or x.Rate * math.min(3, math.sqrt(vol / 0.832))
			elseif x:IsA("Trail") or x:IsA("Beam") then x.Enabled = true end
		end
		d.Parent = target
	end
	src:Destroy()
end

---------------------------------------------------------------- อาวุธบนตัว/ในมือ
local made = {}
local function clearMade()
	for _, m in pairs(made) do m.model:Destroy() end
	made = {}
end
local function toolKind(t)
	local n = t.Name:lower()
	if find("Gun", t.Name) or n:find("gun") or n:find("revol") or t.Name == "GunTool" then return "Gun" end
	if find("Knife", t.Name) or n:find("knife") or n:find("scythe") or t.Name == "KnifeTool" then return "Knife" end
end
local function updateWeapon(slot, kind, source, build)
	local name = save.sel[kind]
	local cur = made[slot]
	if cur and (cur.source ~= source or cur.name ~= name or not cur.model.Parent) then
		cur.model:Destroy()
		made[slot], cur = nil, nil
	end
	local entry = name and find(kind, name)
	if not source or not entry then return end
	if not cur then
		local m, h, grip = cloneWeapon(entry)
		if not h then m:Destroy() return end
		local info = { model = m, source = source, name = name }
		if build(m, h, grip, info) == false then m:Destroy() return end
		addFx(m, kind)
		made[slot] = info
	end
	hide(source)
end
local function updateWeapons(char)
	local held = {}
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") and t:FindFirstChild("Handle") then
			local k = toolKind(t)
			if k then held[k] = t end
		end
	end
	for _, kind in ipairs({ "Knife", "Gun" }) do
		local tool = held[kind]
		-- ในมือ: ใช้ Grip ของสกินจริง ตำแหน่งจึงตรงกับตอนเกมสวมให้
		updateWeapon("hand" .. kind, kind, tool, function(m, h, grip)
			attach(m, h, tool.Handle, tool.Grip, grip)
		end)
		local back = char:FindFirstChild("MM_Back_" .. kind)
		updateWeapon("back" .. kind, kind, back, function(m, h, grip, info)
			local body, rel = backPose(char, kind, h, grip, save.sel[kind])
			if not body then return false end
			info.rel, info.body, info.mesh = rel, body.Name, meshKey(h)
				info.frame = frameOf(BASE[kind], h, grip)
			info.weld = attach(m, h, body, adjusted(kind, save.sel[kind], rel, info.frame), CFrame.new())
		end)
	end
end

-- ปืนกระบอกที่สอง (การ์ดถือปืนคู่): หาจาก MeshId เดียวกับปืนจริง หรือชิ้นที่ต่ออยู่กับมือซ้าย
local extras = {}
local function meshId(p)
	local k = meshKey(p)
	if k ~= p.Name then return k:match("%d+") end
end
local function ours(o, char)
	while o and o ~= char do
		if o.Name:sub(1, 3) == "SV_" then return true end
		o = o.Parent
	end
	return false
end
local function dropExtra(part)
	extras[part].model:Destroy()
	extras[part] = nil
end
local function clearExtras()
	for part in pairs(extras) do dropExtra(part) end
end
local function scanExtras()
	local char = lp.Character
	if not char then return end
	local found = {}
	for _, kind in ipairs({ "Knife", "Gun" }) do
		local name = save.sel[kind]
		local entry = name and find(kind, name)
		-- อาวุธจริงหลัก: ในมือ ในกระเป๋า และที่สะพายอยู่
		local mains, keys = {}, {}
		local function learnKey(o)
			local h = o and o:FindFirstChild("Handle")
			if h then
				local id = meshId(h)
				if id then keys[id] = true end
			end
		end
		local held -- กระบอกที่ updateWeapons จัดการอยู่แล้ว
		for _, box in ipairs({ char, lp:FindFirstChildOfClass("Backpack") }) do
			for _, t in ipairs(box:GetChildren()) do
				if t:IsA("Tool") and toolKind(t) == kind then
					learnKey(t)
					if box == char and t:FindFirstChild("Handle") then held = t end
				end
			end
		end
		if held then mains[held] = true end
		local back = char:FindFirstChild("MM_Back_" .. kind)
		if back then
			learnKey(back)
			mains[back] = true
		end
		if entry then
			for _, d in ipairs(char:GetDescendants()) do
				if d:IsA("BasePart") and not ours(d, char) then
					local inMain = false
					for o in pairs(mains) do
						local h = o:FindFirstChild("Handle")
						-- ชิ้นในกระบอกหลักนับเฉพาะที่อยู่ห่างจากด้าม (ปืนอีกกระบอกใน Tool เดียวกัน)
						if d == h or (d:IsDescendantOf(o) and h and (d.Position - h.Position).Magnitude < 1) then
							inMain = true
							break
						end
					end
					local twin = d.Name == "Handle" and (d.Parent.Name:sub(1, 8 + #kind) == "MM_Back_" .. kind
						or (d.Parent:IsA("Tool") and toolKind(d.Parent) == kind))
					local id = meshId(d)
					if not inMain and (twin or (id and keys[id])) then found[d] = { kind = kind, name = name } end
				end
			end
		end
		-- ปืนในมือซ้าย: ต่อกับ LeftHand ด้วย Motor6D/Weld (แม้ MeshId ไม่ตรง)
		local left = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
		if entry and kind == "Gun" and held and left then
			for _, j in ipairs(char:GetDescendants()) do
				if j:IsA("JointInstance") and (j.Part0 == left or j.Part1 == left) then
					local other = j.Part0 == left and j.Part1 or j.Part0
					if other and other.Parent ~= char and other ~= held:FindFirstChild("Handle")
						and not other:FindFirstAncestorWhichIsA("Accessory") and not ours(other, char) then
						found[other] = { kind = kind, name = name }
					end
				end
			end
		end
	end
	for part, e in pairs(extras) do
		local f = found[part]
		if not f or f.name ~= e.name or not e.model.Parent then dropExtra(part) end
	end
	for part, f in pairs(found) do
		if extras[part] then -- ปรับท่าตามกระบอกหลัก
			local slot = made["hand" .. f.kind] or made["back" .. f.kind]
			local mainH = slot and slot.source.Parent and slot.source:FindFirstChild("Handle")
			if mainH and slot.model.PrimaryPart then
				extras[part].weld.C0 = mainH.CFrame:ToObjectSpace(slot.model.PrimaryPart.CFrame)
			end
		else
			local entry = find(f.kind, f.name)
			local m, h, grip = cloneWeapon(entry)
			local slot = made["hand" .. f.kind] or made["back" .. f.kind]
			local mainH = slot and slot.source.Parent and slot.source:FindFirstChild("Handle")
			local rel
			if h and mainH and slot.model.PrimaryPart then -- วางแบบเดียวกับกระบอกหลัก
				rel = mainH.CFrame:ToObjectSpace(slot.model.PrimaryPart.CFrame)
			elseif h then -- ไม่มีกระบอกหลักให้เทียบ: จัดแกนให้ตรงกับของจริง
				local tmp = Instance.new("Model")
				local copy = part:Clone()
				copy:ClearAllChildren()
				local mesh = part:FindFirstChildWhichIsA("DataModelMesh")
				if mesh then mesh:Clone().Parent = copy end
				copy.Transparency, copy.Parent = 0, tmp
				rel = part.CFrame:ToObjectSpace(copy.CFrame * frameOf(BASE[f.kind], copy, grip))
					* h.CFrame:ToObjectSpace(h.CFrame * frameOf(BASE[f.kind], h, grip)):Inverse()
				tmp:Destroy()
			end
			if rel then
				local weld = attach(m, h, part, rel, CFrame.new())
				addFx(m, f.kind)
				extras[part] = { model = m, weld = weld, name = f.name, kind = f.kind }
			else
				m:Destroy()
			end
		end
	end
end
local function hideExtras()
	for part in pairs(extras) do
		local box = part.Parent
		if part.Name == "Handle" and box and box ~= lp.Character then hide(box) end
		part.LocalTransparencyModifier = 1
		hidden[part] = true
	end
end

-- ตอนถืออาวุธ เกมตั้ง Handle ที่สะพายให้โปร่งใส ของเราต้องหายด้วย ไม่งั้นเห็นสองเล่ม
local function follow(info, handle)
	local off = handle ~= nil and handle.Transparency >= 1
	if off then
		info.offFx = info.offFx or {}
		for _, d in ipairs(info.model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			elseif (d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("PointLight")) and d.Enabled then
				d.Enabled, info.offFx[d] = false, true
				if d:IsA("ParticleEmitter") then d:Clear() end
			end
		end
	elseif info.offFx then
		for d in pairs(info.offFx) do d.Enabled = true end
		for _, p in ipairs(parts(info.model)) do p.LocalTransparencyModifier = 0 end
		info.offFx = nil
	end
end

---------------------------------------------------------------- เส้นสายรุ้งตรงเท้า (เอฟเฟคที่ใส่ให้สัตว์เลี้ยง)
local feet -- { char, name, objs }
local function clearTrail()
	if feet then
		for _, o in ipairs(feet.objs) do o:Destroy() end
		feet = nil
	end
end
local function petTrail()
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local name = save.sel.Pet and save.fx.Pet
	local entry = root and name and find("Effect", name)
	local template = entry and entry.obj:FindFirstChildWhichIsA("Trail", true)
	if not entry or not (template or norm(entry.name) == "rainbow") then return clearTrail() end
	if feet and feet.char == char and feet.name == name and feet.objs[1].Parent == root then return end
	clearTrail()
	local hum = char:FindFirstChildOfClass("Humanoid")
	local y = -((hum and hum.HipHeight or 2) + root.Size.Y / 2) + 0.15
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a0.Position, a0.Parent = "SV_Trail0", Vector3.new(-0.9, y, 0), root
	a1.Name, a1.Position, a1.Parent = "SV_Trail1", Vector3.new(0.9, y, 0), root
	local trail
	if template then
		trail = template:Clone() -- สี/ลาย/ระยะ ตามของเกม
	else
		trail = Instance.new("Trail")
		local keys = {}
		for i = 0, 6 do
			table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 7, 1, 1)))
		end
		trail.Color = ColorSequence.new(keys)
		trail.Lifetime, trail.LightEmission = 1.2, 1
		trail.Transparency = NumberSequence.new(0.1, 1)
	end
	trail.Name, trail.Attachment0, trail.Attachment1, trail.Enabled = "SV_Trail", a0, a1, true
	trail.Parent = root
	feet = { char = char, name = name, objs = { trail, a0, a1 } }
end

---------------------------------------------------------------- สัตว์เลี้ยง
local pet
local function clearPet()
	if pet then pet.model:Destroy() pet = nil end
end
local function petName()
	return save.sel.Pet and save.petNames[save.sel.Pet] or ""
end
local function setPetName()
	if not pet then return end
	local root = pet.model.PrimaryPart
	local old = root:FindFirstChild("SV_Name")
	if old then old:Destroy() end
	local own = pet.model:FindFirstChild("PetName", true)
	local label = own and own:IsA("BillboardGui") and own:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		label.Text = petName() ~= "" and petName() or save.sel.Pet
		return
	end
	local name = petName()
	if name == "" then return end
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Size, bb.StudsOffsetWorldSpace = "SV_Name", UDim2.fromScale(5, 1), Vector3.new(0, pet.height, 0)
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.Text = UDim2.fromScale(1, 1), 1, name
	t.TextScaled, t.Font, t.TextColor3, t.TextStrokeTransparency = true, Enum.Font.GothamBold, Color3.new(1, 1, 1), 0
	t.Parent, bb.Parent = bb, root
end
local function petRoot(m)
	return m.PrimaryPart or m:FindFirstChild("RootPart", true) or m:FindFirstChild("Aura") or parts(m)[1]
end
local function spawnPet()
	clearPet()
	local e = save.sel.Pet and find("Pet", save.sel.Pet)
	if not e then return end
	local m = e.obj:Clone()
	strip(m)
	local root = petRoot(m)
	if not root then return end
	m.PrimaryPart = root
	for _, p in ipairs(parts(m)) do harmless(p) p.Anchored = false end
	root.Anchored = true
	m.Parent = workspace.CurrentCamera
	weldLoose(root, parts(m))
	addFx(m, "Pet")
	local top = 0
	for _, p in ipairs(parts(m)) do
		if p.Name ~= "Aura" and p.Transparency < 1 then
			top = math.max(top, p.Position.Y + p.Size.Magnitude / 3 - root.Position.Y)
		end
	end
	pet = { model = m, base = save.petRot[e.name] and cf(save.petRot[e.name]) or root.CFrame.Rotation, height = math.clamp(top, 1, 3) + 0.6 }
	setPetName()
	local anim = m:FindFirstChild("Idle", true)
	local ctl = m:FindFirstChildWhichIsA("AnimationController", true) or m:FindFirstChildWhichIsA("Humanoid", true)
	if anim and anim:IsA("Animation") and ctl then
		pcall(function()
			local animator = ctl:FindFirstChildOfClass("Animator") or Instance.new("Animator", ctl)
			local tr = animator:LoadAnimation(anim)
			tr.Looped = true
			tr:Play()
		end)
	end
end
local function isMine(model)
	for _, v in pairs(model:GetAttributes()) do
		if v == lp.UserId or v == lp.Name then return true end
	end
	local o = model:FindFirstChild("Owner")
	return o and o:IsA("ValueBase") and (o.Value == lp or o.Value == lp.Name or o.Value == lp.UserId)
end

local function petModels()
	local t = {}
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:FindFirstChild("PetNameAnchor") then table.insert(t, m) end
	end
	return t
end
local function owner(m)
	local root = petRoot(m)
	if not root then return end
	local best, dist = nil, 12
	for _, pl in ipairs(Players:GetPlayers()) do
		local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		local d = hrp and (hrp.Position - root.Position).Magnitude
		if d and d < dist then best, dist = pl, d end
	end
	return best, root
end
local function learnPets()
	for _, m in ipairs(petModels()) do
		local pl, root = owner(m)
		local hrp = pl and pl.Character.HumanoidRootPart
		-- จำเฉพาะตอนเจ้าของยืนนิ่ง สัตว์จะหันตรงกับเจ้าของแล้ว
		if hrp and hrp.AssemblyLinearVelocity.Magnitude < 0.5 then
			local _, yaw = hrp.CFrame:ToOrientation()
			save.petRot[m.Name] = { (CFrame.Angles(0, yaw, 0):Inverse() * root.CFrame.Rotation):GetComponents() }
		end
	end
end
local petHidden = {}
local function hideRealPet()
	local all, mine = petModels(), {}
	for _, m in ipairs(all) do
		if isMine(m) then mine[m] = true end
	end
	if not next(mine) then
		for _, m in ipairs(all) do
			if owner(m) == lp then mine[m] = true end
		end
	end
	for m in pairs(petHidden) do
		if not mine[m] then
			for _, d in ipairs(m:GetDescendants()) do
				if hidden[d] ~= nil then restore(d, hidden[d]) hidden[d] = nil end
			end
			petHidden[m] = nil
		end
	end
	for m in pairs(mine) do
		hide(m)
		petHidden[m] = true
	end
end

local petPos
on(RunService.Heartbeat, function(dt)
	local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	if not pet or not hrp or not pet.model.PrimaryPart then return end
	local goal = hrp.CFrame:PointToWorldSpace(Vector3.new(-2.5, 0.5, 2.5))
	if not petPos or (petPos - goal).Magnitude > 30 then petPos = goal end
	petPos = petPos:Lerp(goal, math.min(1, dt * 8))
	local _, yaw = hrp.CFrame:ToOrientation()
	local turn = yaw
	local bob = Vector3.new(0, math.sin(os.clock() * 3) * 0.25, 0)
	pet.model:PivotTo(CFrame.new(petPos + bob) * CFrame.Angles(0, turn, 0) * pet.base)
end)

-- รันหลังกล้อง เพื่อไม่ให้สคริปต์กล้องคืนค่าความโปร่งใส
RunService:BindToRenderStep("SkinVisual", Enum.RenderPriority.Camera.Value + 2, function()
	local char = lp.Character
	if not char then return end
	updateWeapons(char)
	hideExtras()
	for slot, m in pairs(made) do
		if slot:sub(1, 4) == "back" then follow(m, m.source:FindFirstChild("Handle")) end
	end
	for part, e in pairs(extras) do follow(e, part) end
	-- ให้อาวุธที่ถือยังมองเห็นในมุมมองบุคคลที่หนึ่ง
	for slot, m in pairs(made) do
		if slot:sub(1, 4) == "hand" then
			for _, p in ipairs(parts(m.model)) do p.LocalTransparencyModifier = 0 end
		end
	end
	if save.sel.Pet then hideRealPet() end
end)

local nameBox
local render
local function refresh()
	if nameBox then nameBox.Text = petName() end
	clearMade()
	clearExtras()
	unhideAll()
	spawnPet()
	store()
	if render then render() end
end

---------------------------------------------------------------- UI
local function new(cls, props, parent)
	local o = Instance.new(cls)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function image(parent, tex)
	return new("ImageLabel", { Name = "SV_Icon", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Image = tex, ScaleType = Enum.ScaleType.Fit }, parent)
end
local ICON_FLIP = {} -- ถ้าเคียวตัวไหนยังหันซ้าย ใส่ชื่อ เช่น { Phoenix_Scythe = true }
local function isScythe(entry)
	local n = (entry.name .. " " .. (entry.obj:GetAttribute("DisplayName") or "")):lower()
	return entry.cat == "Knife" and (n:find("scythe") or n:find("reaper") or n:find("sickle")) ~= nil
end
-- ประกอบชิ้นส่วนตาม Weld/Motor6D (ใน ViewportFrame ข้อต่อไม่ทำงานเอง ชิ้นส่วนจึงหลุด/หาย)
local function assemble(m, root)
	local joints, placed = {}, { [root] = true }
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then table.insert(joints, d) end
	end
	local moved = true
	while moved do
		moved = false
		for _, j in ipairs(joints) do
			local a, b = j.Part0, j.Part1
			if placed[a] and not placed[b] then
				b.CFrame = a.CFrame * j.C0 * j.C1:Inverse()
				placed[b], moved = true, true
			elseif placed[b] and not placed[a] then
				a.CFrame = b.CFrame * j.C1 * j.C0:Inverse()
				placed[a], moved = true, true
			end
		end
	end
end
-- วางกล้องให้อาวุธอยู่กลางกรอบ และเว้นขอบ ไม่ล้น (คิดสัดส่วนกว้าง/สูงของกรอบด้วย)
local function fit(vp, cam, rot, list)
	local pts = {}
	for _, p in ipairs(list) do
		if p.Transparency < 1 then
			local mesh = p:FindFirstChildWhichIsA("DataModelMesh")
			local off = mesh and mesh.Offset or Vector3.zero
			for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
				local world = p.CFrame:PointToWorldSpace(off + p.Size * Vector3.new(x, y, z) / 2)
				table.insert(pts, rot:PointToObjectSpace(world))
			end end end
		end
	end
	if #pts == 0 then return end
	local lo, hi = pts[1], pts[1]
	for _, v in ipairs(pts) do lo, hi = lo:Min(v), hi:Max(v) end
	local mid = (lo + hi) / 2
	local function place()
		local a = vp.AbsoluteSize
		local aspect = (a.X > 0 and a.Y > 0) and a.X / a.Y or 0.8
		local t, dist = math.tan(math.rad(cam.FieldOfView) / 2), 0.1
		for _, v in ipairs(pts) do
			local need = math.max(math.abs(v.X - mid.X) / (t * aspect), math.abs(v.Y - mid.Y) / t) / 0.84
			dist = math.max(dist, v.Z - mid.Z + need)
		end
		cam.CFrame = rot + rot:VectorToWorldSpace(mid + Vector3.new(0, 0, dist))
	end
	place()
	vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
end
-- แกนของไอคอน: X = ด้ามไปปลาย, Y = ด้านบน (จุดจับอยู่ล่าง) เหมือนกันทุกสกิน
local function iconFrame(kind, h, grip)
	local f = frameOf(BASE[kind], h, grip)
	local long = f.XVector
	local up = f.YVector:Cross(long)
	if (grip.Position - f.Position):Dot(up) > 0 then up = -up end
	local size = localBox(h)
	return CFrame.fromMatrix(f.Position, long, up, long:Cross(up)), math.max(size.X, size.Y, size.Z)
end
local function learnIcons()
	local inv = lp.PlayerGui:FindFirstChild("inventoryGui")
	if not inv then return end
	for _, vp in ipairs(inv:GetDescendants()) do
		if vp.Name == "WeaponViewport" and vp:IsA("ViewportFrame") then
			local cat, button, mine = nil, nil, false
			local a = vp.Parent
			while a and a ~= inv do
				local n = a.Name
				if n:sub(1, 3) == "SV_" then mine = true end
				if n == "woodframe_knife" or n == "FrameDetails_knife" then cat = "Knife" end
				if n == "woodframe_gun" or n == "FrameDetails_gun" then cat = "Gun" end
				if a:IsA("GuiButton") then button = button or a end
				a = a.Parent
			end
			local cam = vp.CurrentCamera or vp:FindFirstChildWhichIsA("Camera", true)
			local h = vp:FindFirstChild("Handle", true)
			if cat and cam and h and not mine then
				local nameLabel = button and button:FindFirstChild(cat == "Knife" and "Text_knife" or "Text_gun")
				local known = nameLabel and find(cat, nameLabel.Text)
				if nameLabel and not known then
					for _, e in ipairs(DB[cat]) do
						if e.obj:GetAttribute("DisplayName") == nameLabel.Text then known = e break end
					end
				end
				if not save.iconRel[cat] and known then -- จำมุมกล้องของเกมครั้งเดียว
					local f, len = iconFrame(cat, h, known.obj.Grip)
					save.iconRel[cat] = { cf = { (h.CFrame * f):ToObjectSpace(cam.CFrame):GetComponents() },
						fov = cam.FieldOfView, size = len }
					store()
					for _, d in ipairs(inv:GetDescendants()) do -- สร้างปุ่มของเราใหม่ด้วยมุมที่ถูก
						if d:IsA("GuiButton") and d.Name:sub(1, 3) == "SV_" and d.Name ~= "SV_Confirm"
							and d.Name ~= "SV_Catch" then d:Destroy() end
					end
				end
			end
		end
	end
end
local function icon(entry, parent)
	if entry.cat == "Effect" then return image(parent, shopIcon(entry.name)) end
	if entry.obj:IsA("Tool") and entry.obj.TextureId ~= "" and not isScythe(entry) then
		return image(parent, entry.obj.TextureId)
	end
	local vp = new("ViewportFrame", { Name = "SV_Icon", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(210, 210, 210), LightColor = Color3.new(1, 1, 1) }, parent)
	local m = Instance.new("Model")
	local src = entry.obj:Clone() -- โคลนทั้งก้อน ข้อต่อจะชี้ชิ้นส่วนชุดใหม่ถูกต้อง
	for _, c in ipairs(src:GetChildren()) do c.Parent = m end
	src:Destroy()
	strip(m)
	local face
	if entry.cat == "Pet" then
		local root = petRoot(m)
		if root then
			local rot = save.petRot[entry.name] and cf(save.petRot[entry.name]) or root.CFrame.Rotation
			face = root.CFrame:VectorToWorldSpace(rot:VectorToObjectSpace(Vector3.new(0.5, 0.25, -1))).Unit
		end
	end
	-- Part "Aura" มองไม่เห็นแต่มีขนาดใหญ่ ถ้าไม่ลบ ไอคอนจะเล็กหรือเบี้ยว
	local aura = m:FindFirstChild("Aura")
	if aura and aura:IsA("BasePart") and aura.Transparency >= 0.9 then aura:Destroy() end
	local anchor = m:FindFirstChild("Handle") or m:FindFirstChild("RootPart") or parts(m)[1]
	if anchor then assemble(m, anchor) end
	for _, p in ipairs(parts(m)) do p.Anchored = true end
	m.PrimaryPart = m:FindFirstChild("Handle") or m:FindFirstChild("RootPart") or parts(m)[1]
	if not m.PrimaryPart then return vp end
	m.Parent = vp
	local box, size = m:GetBoundingBox()
	local cam = new("Camera", { FieldOfView = 30 }, vp)
	local dir, up, span
	if entry.cat == "Pet" then
		dir, up = face or box.LookVector, Vector3.yAxis
		span = math.max(size.X, size.Y, size.Z)
	else
		-- มองตามแกนที่บางที่สุด และวางด้ามยาวเป็นแนวทแยง
		local a = { { size.X, box.RightVector }, { size.Y, box.UpVector }, { size.Z, box.LookVector } }
		table.sort(a, function(x, y) return x[1] < y[1] end)
		dir, up = box:VectorToWorldSpace(iconFace(size)), (a[3][2] + a[2][2]).Unit
		span = math.max(a[3][1] * 0.9, a[2][1])
	end
	cam.CFrame = CFrame.lookAt(box.Position + dir * span * 2.1, box.Position, up)
	local h = m:FindFirstChild("Handle")
	if entry.cat ~= "Pet" and h and entry.obj:IsA("Tool") then
		local f = iconFrame(entry.cat, h, entry.obj.Grip)
		local world, style = h.CFrame * f, save.iconRel[entry.cat]
		local view
		if isScythe(entry) then -- ด้ามตั้ง ใบเคียวหันขวา
			local side = ICON_FLIP[entry.name] and -1 or 1
			view = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, side, 0), Vector3.xAxis, Vector3.new(0, 0, -side))
				* CFrame.Angles(0, 0, math.rad(20))
		elseif style then -- มุมเดียวกับ WeaponViewport ของเกม
			view = cf(style.cf).Rotation
			cam.FieldOfView = style.fov
		else -- ปืนหันปลายไปทางขวา ด้ามอยู่ล่าง / มีดเฉียง 45 องศา
			local tilt = math.rad(entry.cat == "Knife" and 45 or 20)
			view = CFrame.lookAt(Vector3.new(0, 0, 1), Vector3.zero, Vector3.new(math.sin(tilt), math.cos(tilt), 0)).Rotation
		end
		fit(vp, cam, world.Rotation * view, parts(m))
	end
	vp.CurrentCamera = cam
	return vp
end

local fxTarget = "Knife"
local injectInventory

local function applyName(text)
	if not save.sel.Pet then return "" end
	local stop = utf8.offset(text, 25) -- จำกัด 24 ตัวอักษร ไม่ตัดกลางอักษรไทย
	if stop then text = text:sub(1, stop - 1) end
	text = text:match("^%s*(.-)%s*$")
	save.petNames[save.sel.Pet] = text
	if nameBox then nameBox.Text = text end
	setPetName()
	store()
	return text
end

local function pick(entry)
	if entry.cat == "Effect" then
		save.fx[fxTarget] = entry.name
	else
		save.sel[entry.cat] = entry.name
	end
	refresh()
	injectInventory()
end

local gui = new("ScreenGui", { Name = "SkinVisualGui", ResetOnSpawn = false, DisplayOrder = 50 }, lp:WaitForChild("PlayerGui"))
local function button(text, parent, props, fn)
	local b = new("TextButton", { Text = text, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = Color3.fromRGB(45, 45, 60), BorderSizePixel = 0 }, parent)
	for k, v in pairs(props or {}) do b[k] = v end
	new("UICorner", {}, b)
	on(b.Activated, fn)
	return b
end
local win = new("Frame", { Size = UDim2.fromScale(0.7, 0.75), Position = UDim2.fromScale(0.15, 0.12),
	BackgroundColor3 = Color3.fromRGB(22, 22, 30), Visible = false, Active = true }, gui)
new("UICorner", {}, win)
button("SKINS v17", gui, { Size = UDim2.fromOffset(84, 32), Position = UDim2.new(0, 8, 0.4, 0) }, function()
	win.Visible = not win.Visible
end)
local tabs = new("Frame", { Size = UDim2.new(1, -12, 0, 32), Position = UDim2.fromOffset(6, 6), BackgroundTransparency = 1 }, win)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, tabs)
local bar = new("Frame", { Size = UDim2.new(1, -12, 0, 30), Position = UDim2.new(0, 6, 1, -36), BackgroundTransparency = 1 }, win)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, bar)
local grid = new("ScrollingFrame", { Size = UDim2.new(1, -12, 1, -84), Position = UDim2.fromOffset(6, 44), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6 }, win)
new("UIGridLayout", { CellSize = UDim2.fromOffset(92, 110), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, grid)

local current = "Knife"
local function show(cat)
	current = cat
	for _, c in ipairs(grid:GetChildren()) do if c:IsA("GuiButton") then c:Destroy() end end
	for i, e in ipairs(DB[cat]) do
		local b = button("", grid, { LayoutOrder = i }, function() pick(e) end)
		local holder = new("Frame", { Size = UDim2.new(1, 0, 1, -30), BackgroundTransparency = 1 }, b)
		pcall(icon, e, holder)
		new("TextLabel", { Size = UDim2.new(1, -4, 0, 30), Position = UDim2.new(0, 2, 1, -30), BackgroundTransparency = 1,
			Text = e.name .. "\n[" .. e.tier .. "]", TextColor3 = Color3.new(1, 1, 1), TextScaled = true, Font = Enum.Font.Gotham }, b)
	end
end
local tabBtn = {}
for _, c in ipairs(ORDER) do
	tabBtn[c] = button(TH[c] .. " (" .. #DB[c] .. ")", tabs, { Size = UDim2.new(0.25, -3, 1, 0) }, function() show(c) end)
end

local targetBtn
targetBtn = button("เอฟเฟคใส่: มีด", bar, { Size = UDim2.new(0.3, -4, 1, 0) }, function()
	fxTarget = fxTarget == "Knife" and "Gun" or fxTarget == "Gun" and "Pet" or "Knife"
	targetBtn.Text = "เอฟเฟคใส่: " .. TH[fxTarget]
end)
button("ลบเอฟเฟค", bar, { Size = UDim2.new(0.2, -4, 1, 0) }, function()
	save.fx[fxTarget] = nil
	refresh()
end)
button("ถอดสกิน", bar, { Size = UDim2.new(0.2, -4, 1, 0) }, function()
	local k = current == "Effect" and fxTarget or current
	save.sel[k] = nil
	refresh()
end)
-- ช่องตั้งชื่อสัตว์เลี้ยงที่ลอยตาม
local box = new("TextBox", { Size = UDim2.new(0.3, -4, 1, 0), PlaceholderText = "ชื่อสัตว์เลี้ยง...", Text = "",
	ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = Color3.new(1, 1, 1),
	BackgroundColor3 = Color3.fromRGB(35, 35, 48), BorderSizePixel = 0 }, bar)
new("UICorner", {}, box)
nameBox = box
box.Text = petName()
on(box.FocusLost, function() box.Text = applyName(box.Text) end)

-- ลากหน้าต่าง
local drag, from, pos, dragFrame
local function draggable(handle, frame)
	on(handle.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			drag, from, pos, dragFrame = i, i.Position, frame.Position, frame
		end
	end)
end
draggable(win, win)
on(UIS.InputChanged, function(i)
	if drag and (i == drag or i.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = i.Position - from
		dragFrame.Position = UDim2.new(pos.X.Scale, pos.X.Offset + d.X, pos.Y.Scale, pos.Y.Offset + d.Y)
	end
end)
on(UIS.InputEnded, function(i)
	if i == drag or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = nil end
end)

---------------------------------------------------------------- ใส่ใน Inventory ของเกม
local INV = {
	Knife = { "FrameDetails_knife", "knifeButton", "Image_knife", "Text_knife", "woodframe_knife" },
	Gun = { "FrameDetails_gun", "gunButton", "Image_gun", "Text_gun", "woodframe_gun" },
	Pet = { "FrameDetails_pets", "petButton", "Image_pet", "Text_pet" },
}
local watched = setmetatable({}, { __mode = "k" })
local function keepOnlyMine(img)
	local function check(c)
		if img:FindFirstChild("SV_Icon") and c:IsA("GuiObject") and c.Name ~= "SV_Icon" then
			c.Visible = false
			c:SetAttribute("SV_Hidden", true)
		end
	end
	for _, c in ipairs(img:GetChildren()) do check(c) end
	if not watched[img] then
		watched[img] = true
		on(img.ChildAdded, function(c) task.defer(check, c) end)
	end
end
-- สัตว์เลี้ยง: ใช้งานแบบเดียวกับเกม แตะการ์ด = เลือก แล้วกดปุ่ม Equip / UnEquip ใต้รายการ
local petSel, petTemplate, lastPet -- การ์ดที่เลือกอยู่ / ต้นแบบการ์ด / สัตว์ที่ใส่ล่าสุด

local function hideKeep(o) -- ซ่อนเฉพาะที่โชว์อยู่ จะได้คืนค่าถูก
	if o.Visible then
		o:SetAttribute("SV_Hidden", true)
		o.Visible = false
	end
end
local function unhideKeep(o)
	if o:GetAttribute("SV_Hidden") then
		o:SetAttribute("SV_Hidden", nil)
		o.Visible = true
	end
end
local function forceShow(o) -- โชว์ของที่เกมซ่อนไว้ (ตอนไม่มีสัตว์ตัวจริง)
	if not o.Visible then
		o:SetAttribute("SV_Shown", true)
		o.Visible = true
	end
end
local function unforce(o)
	if o:GetAttribute("SV_Shown") then
		o:SetAttribute("SV_Shown", nil)
		o.Visible = false
	end
end

-- ปุ่มใสวางทับปุ่มจริง: หน้าตาเป็นของเกม 100% แต่กดแล้วไม่ไปถึงสคริปต์เกม (ไม่ยิง Remote)
local function catcher(real, fn)
	if real:FindFirstChild("SV_Catch") then return end
	local c = new("TextButton", { Name = "SV_Catch", Text = "", Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = real.ZIndex + 10 }, real)
	c.Activated:Connect(fn)
end
local function uncatch(real)
	local c = real:FindFirstChild("SV_Catch")
	if c then c:Destroy() end
end

local function getPetTemplate(inv, list)
	if petTemplate then return petTemplate end
	local src, rename
	for _, d in ipairs(inv:GetDescendants()) do
		if d.Name == "petButton" and d.Parent:IsA("LuaSourceContainer") then src = d break end
	end
	src = src or list:FindFirstChild("petButton") -- การ์ดสัตว์ของเกมในรายการ
	if not src then -- ไม่มีสัตว์เลย: ยืมการ์ดมีด (ดีไซน์เดียวกัน)
		for _, d in ipairs(inv:GetDescendants()) do
			if d.Name == "knifeButton" and d.Parent:IsA("LuaSourceContainer") then src, rename = d, true break end
		end
	end
	if not src then return end
	local t = src:Clone()
	t:SetAttribute("SV_Hidden", nil)
	if rename then
		local i, x = t:FindFirstChild("Image_knife"), t:FindFirstChild("Text_knife")
		if i then i.Name = "Image_pet" end
		if x then x.Name = "Text_pet" end
	end
	for _, d in ipairs(t:GetDescendants()) do
		if d.Name == "SelectionStroke" or d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	petTemplate = t
	return t
end

-- ใช้ปุ่ม Equip / No (UnEquip_Button) ตัวจริงในหมวดสัตว์เลี้ยง + กรอบเหลืองรอบการ์ดที่เลือก
local function updatePetButtons()
	local inv = lp.PlayerGui:FindFirstChild("inventoryGui")
	local frame = inv and inv:FindFirstChild("FrameDetails_pets", true)
	if not frame then return end
	local equipped = save.sel.Pet
	if equipped ~= lastPet then petSel, lastPet = nil, equipped end -- เปลี่ยนจากเมนูอื่น
	local target = petSel or equipped
	local worn = equipped ~= nil and target == equipped -- ใส่อยู่ = ปุ่ม No, ยังไม่ใส่ = ปุ่ม Equip
	local function use(name, show, fn)
		local real = frame:FindFirstChild(name)
		if not real then return end
		if real:GetAttribute("SV_Orig") == nil then real:SetAttribute("SV_Orig", real.Visible) end
		real:SetAttribute("SV_Want", show)
		catcher(real, fn)
		real.Visible = show
		if not watched[real] then
			watched[real] = true
			on(real:GetPropertyChangedSignal("Visible"), function() -- เกมสั่งซ่อน/โชว์ ให้กลับตามสถานะเรา
				local want = real:GetAttribute("SV_Want")
				if want ~= nil and real.Visible ~= want then real.Visible = want end
			end)
		end
	end
	use("Equip_Button", not worn, function()
		local e = petSel and find("Pet", petSel)
		if e then pick(e) end
	end)
	use("UnEquip_Button", worn, function()
		petSel, save.sel.Pet, lastPet = save.sel.Pet, nil, nil
		refresh()
		injectInventory()
	end)
	local list = frame:FindFirstChildWhichIsA("ScrollingFrame")
	if not list then return end
	for _, card in ipairs(list:GetChildren()) do
		if card.Name:sub(1, 3) == "SV_" and card:IsA("GuiButton") then
			local stroke = card:FindFirstChild("SV_Select")
			if card.Name == "SV_" .. (target or "") then
				if not stroke then
					new("UIStroke", { Name = "SV_Select", Color = Color3.fromRGB(255, 200, 50), Thickness = 2.5,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
				end
			elseif stroke then
				stroke:Destroy()
			end
		end
	end
end
-- ซ่อนรายการสัตว์ของเกม ให้ทั้งรายการเป็น skin mod (ไม่ยิง Remote)
local function hideGameItem(c)
	if c:IsA("GuiObject") and c.Name:sub(1, 3) ~= "SV_" then hideKeep(c) end
end

injectInventory = function()
	local inv = lp.PlayerGui:FindFirstChild("inventoryGui")
	if not inv then return end
	for cat, n in pairs(INV) do
		local frame = inv:FindFirstChild(n[1], true)
		local list = frame and frame:FindFirstChildWhichIsA("ScrollingFrame")
		local template
		for _, d in ipairs(inv:GetDescendants()) do
			if d.Name == n[2] and d.Parent:IsA("LuaSourceContainer") then template = d break end
		end
		if cat == "Pet" and list then template = getPetTemplate(inv, list) end
		if list and template then
			for i, e in ipairs(DB[cat]) do
				if not list:FindFirstChild("SV_" .. e.name) then
					local b = template:Clone()
					b.Name, b.Visible, b.LayoutOrder = "SV_" .. e.name, true, 1000 + i
					local img, txt, stack = b:FindFirstChild(n[3]), b:FindFirstChild(n[4]), b:FindFirstChild("Text_Stack")
					if img then
						img.Image = ""
						-- ลบ viewport ที่ติดมากับปุ่มต้นแบบของเกม
						for _, c in ipairs(img:GetChildren()) do
							if c:IsA("GuiObject") then c:Destroy() end
						end
						pcall(icon, e, img)
						keepOnlyMine(img)
					end
					if txt then txt.Text = e.name end
					if stack then stack.Text = "x1" end
					b.Parent = list
					on(b.Activated, function()
						if cat == "Pet" then
							petSel = e.name
							updatePetButtons()
						else
							pick(e)
						end
					end)
				end
			end
			if cat == "Pet" then
				for _, e in ipairs(DB.Pet) do
					local b = list:FindFirstChild("SV_" .. e.name)
					local t = b and b:FindFirstChild(n[4])
					if t then t.Text = save.petNames[e.name] and save.petNames[e.name] ~= "" and save.petNames[e.name] or e.name end
				end
				for _, c in ipairs(list:GetChildren()) do hideGameItem(c) end
				if not watched[list] then
					watched[list] = true
					on(list.ChildAdded, function(c) task.defer(hideGameItem, c) end)
				end
				updatePetButtons()
			end
			local mine, theirs = list:FindFirstChild("SV_Layout"), false
			for _, c in ipairs(list:GetChildren()) do
				if c:IsA("UIGridStyleLayout") and c ~= mine then theirs = true end
			end
			if theirs and mine then mine:Destroy()
			elseif not theirs and not mine then
				new("UIGridLayout", { Name = "SV_Layout", CellSize = UDim2.fromScale(0.3, 0.12), SortOrder = Enum.SortOrder.LayoutOrder }, list)
			end
			list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		end
		-- ช่องที่กำลังใส่: ซ่อนรูปของเกมไว้ใต้รูปเรา ไม่ให้ซ้อนกัน
		local slot = n[5] and inv:FindFirstChild(n[5], true)
		local img
		if slot then img = slot:FindFirstChild("ImageLabel")
		elseif cat == "Pet" then img = inv:FindFirstChild("Pet_Image", true) end
		if img then
			local e = save.sel[cat] and find(cat, save.sel[cat])
			local old = img:FindFirstChild("SV_Icon")
			if old and (not e or img:GetAttribute("SV_Skin") ~= e.name) then
				old:Destroy()
				old = nil
			end
			if e then
				if cat == "Pet" then forceShow(img) end
				img:SetAttribute("SV_Skin", e.name)
				img.Image = ""
				if not old then pcall(icon, e, img) end
				keepOnlyMine(img)
				local label = cat == "Pet" and inv:FindFirstChild("Name_Pet", true)
				if label then label.Text = petName() ~= "" and petName() or e.name end
			else
				img:SetAttribute("SV_Skin", nil)
				unforce(img)
				for _, c in ipairs(img:GetChildren()) do
					if c:IsA("GuiObject") and c:GetAttribute("SV_Hidden") then
						c.Visible = true
						c:SetAttribute("SV_Hidden", nil)
					end
				end
			end
		end
	end
end

local function hookPetFrame()
	local inv = lp.PlayerGui:FindFirstChild("inventoryGui")
	local frame = inv and inv:FindFirstChild("Petframe", true)
	if not frame then return end
	local input = frame:FindFirstChild("TextBox", true)
	local confirm = frame:FindFirstChild("ConfirmButton")
	local label = frame:FindFirstChild("Name_Pet")
	if not input then return end
	local mine = input.Parent:FindFirstChild("SV_NameBox")

	if not save.sel.Pet then -- ไม่ได้ใช้สัตว์ mod: คืนช่องชื่อให้เกม
		if mine then mine:Destroy() end
		unhideKeep(input)
		unforce(input.Parent)
		if confirm then uncatch(confirm) unforce(confirm) end
		if label then
			local old = label:GetAttribute("SV_Text")
			if old then
				label:SetAttribute("SV_Text", nil)
				label.Text = old
			end
			unforce(label)
		end
		return
	end

	local function sync()
		if not save.sel.Pet or not label then return end
		local want = petName() ~= "" and petName() or save.sel.Pet
		if label.Text ~= want then label.Text = want end
	end
	if not mine then
		-- ช่องพิมพ์หน้าตาเดียวกับของเกม ชื่อที่พิมพ์จึงไม่ถูกส่งไปเซิร์ฟเวอร์
		mine = input:Clone()
		mine.Name, mine.ZIndex, mine.ClearTextOnFocus = "SV_NameBox", input.ZIndex + 1, false
		mine.PlaceholderText, mine.Text = "Enter your name", petName()
		mine.Parent = input.Parent
		mine.FocusLost:Connect(function() -- กด Enter หรือแตะที่อื่น ก็บันทึก
			mine.Text = applyName(mine.Text)
			sync()
		end)
	end
	forceShow(input.Parent)
	hideKeep(input)
	mine.Visible = true
	-- เปลี่ยนตัวสัตว์ = โชว์ชื่อของตัวนั้น, ระหว่างพิมพ์ไม่เขียนทับ
	if not mine:IsFocused() and mine.Text ~= petName() then mine.Text = petName() end
	if confirm then
		forceShow(confirm)
		catcher(confirm, function()
			mine.Text = applyName(mine.Text)
			sync()
			injectInventory()
		end)
	end
	if label then
		if label:GetAttribute("SV_Text") == nil then label:SetAttribute("SV_Text", label.Text) end
		forceShow(label)
		if not watched[label] then
			watched[label] = true
			on(label:GetPropertyChangedSignal("Text"), sync) -- เกมเขียนชื่อเดิมทับ ให้เปลี่ยนกลับ
		end
	end
	sync()
end

---------------------------------------------------------------- ร้านค้าเอฟเฟค: แสดงว่า Owned ทุกชิ้น
-- ใช้ปุ่มจริงของเกม ปรับให้ตรงสถานะ Owned ของเกม (ปุ่มเทา ไม่มีราคา) และกันไม่ให้กดซื้อ
local OWNED_COLOR = Color3.fromRGB(120, 122, 130)
local SHOP_PROPS = { "Text", "BackgroundColor3", "AutoButtonColor", "Visible", "Enabled" }
local locks = setmetatable({}, { __mode = "k" })
local function lock(o, prop, value) -- ตั้งค่า และตั้งกลับถ้าเกมเขียนทับ
	local t = locks[o]
	if not t then t = {} locks[o] = t end
	if t[prop] == nil then
		on(o:GetPropertyChangedSignal(prop), function()
			local want = locks[o] and locks[o][prop]
			if want ~= nil and o[prop] ~= want then o[prop] = want end
		end)
	end
	if o:GetAttribute("SV_O_" .. prop) == nil then o:SetAttribute("SV_O_" .. prop, o[prop]) end
	t[prop] = value
	if o[prop] ~= value then o[prop] = value end
end
local SLOT = { knifeButton = "Knife", gunButton = "Gun", petButton = "Pet" }
local function updateShop()
	local shop = lp.PlayerGui:FindFirstChild("ShopGui")
	local list = shop and shop:FindFirstChild("VFX Shop", true)
	if not list then return end
	if not watched[list] then
		watched[list] = true
		on(list.ChildAdded, function() task.defer(updateShop) end)
	end
	for _, card in ipairs(list:GetChildren()) do
		local buy = card:FindFirstChild("Buy/EquibButton")
		if buy and card.Name ~= "VFXSELL_Template" then
			local text = buy:FindFirstChild("Text")
			if text then lock(text, "Text", "Owned") end
			lock(buy, "BackgroundColor3", OWNED_COLOR)
			lock(buy, "AutoButtonColor", false)
			catcher(buy, function() end) -- มีแล้ว กดไม่มีผล
			for _, name in ipairs({ "price", "MM_PremiumBadge" }) do
				local o = card:FindFirstChild(name)
				if o then lock(o, "Visible", false) end
			end
			-- ปุ่มเลือกใส่ มีด/ปืน/สัตว์เลี้ยง ของร้าน
			local key, entry = norm(card.Name), nil
			for _, e in ipairs(DB.Effect) do
				if norm(e.name) == key then entry = e break end
			end
			local select = card:FindFirstChild("select")
			if select then
				lock(select, "Visible", true)
				for name, kind in pairs(SLOT) do
					local b = select:FindFirstChild(name)
					if b then
						catcher(b, function()
							if not entry then return end
							save.fx[kind] = save.fx[kind] ~= entry.name and entry.name or nil
							refresh()
							updateShop()
						end)
						local ring = b:FindFirstChild("Equib")
						if ring then lock(ring, "Enabled", entry ~= nil and save.fx[kind] == entry.name) end
					end
				end
			end
		end
	end
end
local function restoreShop()
	locks = {}
	local shop = lp.PlayerGui:FindFirstChild("ShopGui")
	if not shop then return end
	for _, d in ipairs(shop:GetDescendants()) do
		for _, prop in ipairs(SHOP_PROPS) do
			local v = d:GetAttribute("SV_O_" .. prop)
			if v ~= nil then
				d[prop] = v
				d:SetAttribute("SV_O_" .. prop, nil)
			end
		end
		if d.Name == "SV_Catch" then d:Destroy() end
	end
end

-- ไอคอนบนแถบ Tool (Hotbar ของ Roblox)
local function hotbar()
	local ok, root = pcall(function()
		local gui = game:GetService("CoreGui"):FindFirstChild("RobloxGui")
		return gui and (gui:FindFirstChild("Backpack") or gui:FindFirstChild("Backpack", true))
	end)
	return ok and root or nil
end
-- ที่ที่อาจมีแถบ Tool: ของ Roblox และ UI ที่เกมทำเอง
local function barRoots()
	local t = { hotbar() }
	for _, g in ipairs(lp.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= gui and g.Name ~= "inventoryGui" and g.Name ~= "ShopGui" then table.insert(t, g) end
	end
	return t
end
local function squash(text) return (text:lower():gsub("%s", "")) end
local function updateHotbar()
	local byName, byTex, byMesh = {}, {}, {}
	for _, box in ipairs({ lp.Character, lp:FindFirstChildOfClass("Backpack") }) do
		for _, t in ipairs(box:GetChildren()) do
			local kind = t:IsA("Tool") and toolKind(t)
			if kind then
				if t:GetAttribute("SV_Tex") == nil then t:SetAttribute("SV_Tex", t.TextureId) end
				local tex = t:GetAttribute("SV_Tex")
				local e = save.sel[kind] and find(kind, save.sel[kind])
				if not e then
					t.TextureId = tex
				else
					byName[squash(t.Name)] = e
					if t.ToolTip ~= "" then byName[squash(t.ToolTip)] = e end
					if tex ~= "" then byTex[tex] = e end
					local handle = t:FindFirstChild("Handle")
					local id = handle and meshId(handle)
					if id then byMesh[id] = e end
					-- มีรูปของสกินก็ใช้เลย ไม่มีก็ให้ช่องแสดงชื่อ แล้ววางโมเดลสกินทับ
					t.TextureId = (not isScythe(e)) and e.obj.TextureId or ""
					if t.TextureId ~= "" then
						byName[squash(t.Name)], byName[squash(t.ToolTip)] = nil, nil
					end
				end
			end
		end
	end
	for _, root in ipairs(barRoots()) do
		pcall(function()
			local marked = {}
			for _, d in ipairs(root:GetDescendants()) do
				if not d.Name:find("^SV_") and not d:FindFirstAncestor("SV_Icon") then
					local e
					if d:IsA("TextLabel") then e = byName[squash(d.Text)]
					elseif d:IsA("ViewportFrame") then -- แถบของเกมที่วาดอาวุธเป็น 3 มิติ
						local h = d:FindFirstChild("Handle", true)
						local id = h and meshId(h)
						e = id and byMesh[id]
					elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then e = byTex[d.Image] end
					if e then marked[d.Parent] = marked[d.Parent] or { e = e, from = d } end
				end
			end
			for _, d in ipairs(root:GetDescendants()) do
				if d.Name == "SV_Icon" and not marked[d.Parent] then
					for _, c in ipairs(d.Parent:GetChildren()) do
						if c:IsA("TextLabel") then c.TextTransparency = 0 end
						if c:IsA("ViewportFrame") and c:GetAttribute("SV_Off") then
							c.Visible = true
							c:SetAttribute("SV_Off", nil)
						end
					end
					d:Destroy()
				end
			end
			for slot, info in pairs(marked) do
				local old = slot:FindFirstChild("SV_Icon")
				if old and slot:GetAttribute("SV_Skin") ~= info.e.name then old:Destroy() old = nil end
				if not old then
					slot:SetAttribute("SV_Skin", info.e.name)
					icon(info.e, slot).ZIndex = info.from.ZIndex + 1
				end
				if info.from:IsA("TextLabel") then info.from.TextTransparency = 1 end
				if info.from:IsA("ViewportFrame") then
					info.from:SetAttribute("SV_Off", true)
					info.from.Visible = false
				end
			end
		end)
	end
end

task.spawn(function()
	while alive do
		pcall(learnIcons)
		pcall(updateShop)
		pcall(function()
			if learnShop() then
				filterFx()
				tabBtn.Effect.Text = TH.Effect .. " (" .. #DB.Effect .. ")"
				if current == "Effect" then show("Effect") end
			end
		end)
		pcall(updateHotbar)
		pcall(hookPetFrame)
		task.wait(0.5)
	end
end)

task.spawn(function()
	while alive do
		pcall(scanExtras)
		pcall(petTrail)
		task.wait(0.15)
	end
end)

task.spawn(function()
	while alive do
		pcall(learnPets)
		pcall(learnFx)
		pcall(injectInventory) -- เกมอาจรีเฟรชรายการ จึงเติมซ้ำ
		task.wait(3)
	end
end)
on(lp.CharacterAdded, function()
	task.wait(1)
	refresh()
end)

---------------------------------------------------------------- หน้าจัดท่าอาวุธ
do
	local edit = { kind = "Knife", tab = "move", pos = 2, rot = 3, mini = false }
	local POS, ROT = { 0.01, 0.05, 0.25 }, { 0.1, 1, 5, 15, 90 }
	local WHITE, GREY = Color3.new(1, 1, 1), Color3.fromRGB(45, 45, 60)
	local ACTIVE, GREEN = Color3.fromRGB(70, 110, 220), Color3.fromRGB(50, 140, 80)
	local W, FULL, SMALL = 256, 268, 68

	local panel = new("Frame", { Size = UDim2.fromOffset(W, FULL), Position = UDim2.new(1, -W - 8, 0, 8),
		BackgroundColor3 = Color3.fromRGB(22, 22, 30), BackgroundTransparency = 0.08, Visible = false, Active = true }, gui)
	new("UICorner", {}, panel)
	-- ย่อให้พอดีจอมือถือ
	new("UIScale", { Scale = math.min(1, (workspace.CurrentCamera.ViewportSize.Y - 40) / (FULL + 20)) }, panel)

	local function at(x, y, w, h) return { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h or 28) } end
	local function label(parent, x, y, w, h, text)
		local t = new("TextLabel", { BackgroundTransparency = 1, TextColor3 = WHITE, Font = Enum.Font.GothamBold,
			TextSize = 13, Text = text or "" }, parent)
		for k, v in pairs(at(x, y, w, h)) do t[k] = v end
		return t
	end
	local function input(parent, x, y, w, h, hint)
		local t = new("TextBox", { Text = "", PlaceholderText = hint or "", ClearTextOnFocus = false, Font = Enum.Font.Gotham,
			TextSize = 13, TextColor3 = WHITE, BackgroundColor3 = Color3.fromRGB(35, 35, 48), BorderSizePixel = 0 }, parent)
		for k, v in pairs(at(x, y, w, h)) do t[k] = v end
		new("UICorner", {}, t)
		return t
	end
	local function page(y)
		return new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y),
			Size = UDim2.fromOffset(W, FULL - y) }, panel)
	end

	---------------- ข้อมูลท่า
	local function key()
		local name = save.sel[edit.kind]
		return name and (edit.kind .. "/" .. name)
	end
	local function rebuild(kind)
		local m = made["back" .. kind]
		if m then m.model:Destroy() made["back" .. kind] = nil end
	end
	-- ก่อนปรับละเอียด ให้ยึดท่าอัตโนมัติที่เห็นอยู่ไว้กับสกินนี้ ตำแหน่งจะได้ไม่กระโดด
	local function freeze(k)
		local auto = save.auto[edit.kind]
		if auto and not save.pose[k] and not save.adj[k] then save.pose[k] = { table.unpack(auto) } end
	end
	-- ท่าสุดท้ายที่เห็นบนหลัง ในรูปแบบที่ใช้กับสกินไหนก็ได้
	local function currentPose()
		local name = save.sel[edit.kind]
		local e = name and find(edit.kind, name)
		if not e then return end
		local m, h, grip = cloneWeapon(e)
		if not h then m:Destroy() return end
		local frame = frameOf(BASE[edit.kind], h, grip)
		local final = adjusted(edit.kind, name, baseRel(edit.kind, name, h, grip), frame) * frame
		m:Destroy()
		return final
	end
	local function setPose(comps)
		local k = key()
		if not k then return end
		save.pose[k], save.adj[k] = comps, nil
		rebuild(edit.kind)
		store()
		render()
	end
	local dirty = false
	local function storeSoon() -- กดค้างแล้วไม่ต้องเขียนไฟล์ทุกครั้ง
		if dirty then return end
		dirty = true
		task.delay(0.5, function() dirty = false store() end)
	end
	local function setValue(i, value, relative)
		local k = key()
		if not k then return end
		freeze(k)
		local a = save.adj[k] or {}
		for j = 1, 9 do a[j] = a[j] or 0 end
		a[i] = relative and a[i] + value or value
		if i > 3 then a[i] = (a[i] + 180) % 360 - 180 end
		save.adj[k] = a
		local m = made["back" .. edit.kind]
		if m and m.weld then m.weld.C0 = adjusted(edit.kind, m.name, m.rel, m.frame) end
		storeSoon()
		render()
	end

	---------------- ส่วนหัว
	local kindBtn = button("", panel, at(6, 6, 58, 28), function()
		edit.kind = edit.kind == "Knife" and "Gun" or "Knife"
		render()
	end)
	local header = label(panel, 68, 6, 120, 28, "จัดท่า  (ลากได้)")
	header.Active = true
	draggable(header, panel)
	local miniBtn = button("—", panel, at(192, 6, 28, 28), function()
		edit.mini = not edit.mini
		render()
	end)
	button("X", panel, at(222, 6, 28, 28), function() panel.Visible = false end)

	local function cycle(dir)
		local list, i = DB[edit.kind], 0
		for n, e in ipairs(list) do if e.name == save.sel[edit.kind] then i = n end end
		if #list == 0 then return end
		if i == 0 and dir < 0 then i = 1 end
		save.sel[edit.kind] = list[(i - 1 + dir) % #list + 1].name
		refresh()
	end
	button("<", panel, at(6, 38, 30, 28), function() cycle(-1) end)
	local skin = label(panel, 40, 38, 176, 28)
	skin.TextScaled = true
	button(">", panel, at(220, 38, 30, 28), function() cycle(1) end)

	---------------- แท็บ
	local body = page(70)
	local tabs = {}
	for i, t in ipairs({ { "move", "เลื่อน" }, { "turn", "หมุน" }, { "self", "หมุนตัว" }, { "preset", "เซฟท่า" } }) do
		tabs[t[1]] = button(t[2], body, at(6 + (i - 1) * 61.5, 0, 59, 28), function()
			edit.tab = t[1]
			render()
		end)
	end

	---------------- หน้าเลื่อน/หมุน
	local adjust = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 32), Size = UDim2.fromOffset(W, 166) }, body)
	local NAMES = { move = { "ซ้าย/ขวา", "ขึ้น/ลง", "หน้า/หลัง" }, turn = { "ก้ม/เงย", "หันข้าง", "เอียง" },
		self = { "พลิกด้าน", "หันปลาย", "กระดกปลาย" } }
	local OFFSET = { move = 0, turn = 3, self = 6 }
	local held
	local function holdButton(text, x, y, fn)
		local b = button(text, adjust, at(x, y, 40, 30), function() end)
		b.TextSize = 20
		on(b.InputBegan, function(i)
			if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
			held = i
			fn()
			task.delay(0.4, function() -- กดค้างเพื่อเลื่อนต่อเนื่อง
				while alive and held == i and panel.Visible do
					fn()
					task.wait(0.07)
				end
			end)
		end)
	end
	on(UIS.InputEnded, function(i)
		if i == held or i.UserInputType == Enum.UserInputType.MouseButton1 then held = nil end
	end)
	local function index(row) return row + OFFSET[edit.tab] end
	local function step() return edit.tab == "move" and POS[edit.pos] or ROT[edit.rot] end
	local rowName, values, shown = {}, {}, {}
	for row = 1, 3 do
		local y = (row - 1) * 34
		rowName[row] = label(adjust, 6, y, 72, 30)
		holdButton("-", 80, y, function() setValue(index(row), -step(), true) end)
		values[row] = input(adjust, 124, y, 82, 30) -- พิมพ์ตัวเลขตรงๆ ได้
		on(values[row].FocusLost, function()
			if values[row].Text == shown[row] then return end -- ไม่ได้แก้ตัวเลข
			local v = tonumber((values[row].Text:gsub("[^%d%.%-]", "")))
			if v then setValue(index(row), v, false) else render() end
		end)
		holdButton("+", 210, y, function() setValue(index(row), step(), true) end)
	end
	label(adjust, 6, 104, 40, 26, "ขั้น")
	local chips = {}
	for i = 1, #ROT do
		chips[i] = button("", adjust, at(48, 104, 40, 26), function()
			if edit.tab == "move" then edit.pos = i else edit.rot = i end
			render()
		end)
	end
	-- พลิกรอบแกนของตัวอาวุธเอง จุดกึ่งกลางไม่ขยับ
	local function spin(rot)
		local p = currentPose()
		if p then setPose({ (p * rot):GetComponents() }) end
	end
	button("รีเซ็ต", adjust, at(6, 134, 68), function()
		local k = key()
		if not k then return end
		save.pose[k], save.adj[k] = nil, nil
		rebuild(edit.kind)
		store()
		render()
	end)
	button("พลิกหน้าหลัง", adjust, at(78, 134, 86), function() spin(CFrame.Angles(math.pi, 0, 0)) end)
	button("กลับหัวท้าย", adjust, at(168, 134, 82), function() spin(CFrame.Angles(0, math.pi, 0)) end)

	---------------- หน้าเซฟท่า
	local presetPage = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 32), Size = UDim2.fromOffset(W, 166) }, body)
	local nameInput = input(presetPage, 6, 0, 156, 28, "ตั้งชื่อท่า (ไม่ใส่ก็ได้)")
	local list = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 32),
		Size = UDim2.fromOffset(244, 102), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4 }, presetPage)
	new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local function same(a, b)
		if not a or not b then return false end
		for i = 1, 12 do if math.abs(a[i] - b[i]) > 1e-4 then return false end end
		return true
	end
	local listed -- สร้างรายการใหม่เฉพาะตอนข้อมูลเปลี่ยน
	local function renderList()
		local sig = { edit.kind, save.auto[edit.kind] and table.concat(save.auto[edit.kind], ",") or "" }
		for _, p in ipairs(save.presets) do table.insert(sig, p.kind .. p.name .. table.concat(p.pose, ",")) end
		sig = table.concat(sig, "|")
		if sig == listed then return end
		listed = sig
		for _, c in ipairs(list:GetChildren()) do if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end end
		local count = 0
		for n, p in ipairs(save.presets) do
			if p.kind == edit.kind then
				count = count + 1
				local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(238, 30), LayoutOrder = n }, list)
				local function small(text, x, w, color)
					local b = new("TextButton", { Text = text, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = WHITE,
						BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(w, 30),
						TextTruncate = Enum.TextTruncate.AtEnd }, row)
					new("UICorner", {}, b)
					return b
				end
				local isAuto = same(save.auto[edit.kind], p.pose)
				small(p.name, 0, 132, GREY).Activated:Connect(function() setPose({ table.unpack(p.pose) }) end)
				small(isAuto and "อัตโนมัติ ✓" or "อัตโนมัติ", 135, 70, isAuto and GREEN or GREY).Activated:Connect(function()
					save.auto[edit.kind] = not isAuto and { table.unpack(p.pose) } or nil
					rebuild(edit.kind)
					store()
					render()
				end)
				local del, sure = small("X", 208, 30, Color3.fromRGB(150, 50, 50)), false
				del.Activated:Connect(function()
					if not sure then sure, del.Text = true, "ลบ?" return end
					if isAuto then save.auto[edit.kind] = nil rebuild(edit.kind) end
					table.remove(save.presets, n)
					store()
					render()
				end)
			end
		end
		if count == 0 then
			local hint = label(list, 0, 0, 238, 60, "ยังไม่มีท่าที่เซฟ\nจัดท่าให้ถูก แล้วกด \"เซฟท่านี้\"")
			hint.Font = Enum.Font.Gotham
		end
	end
	button("เซฟท่านี้", presetPage, at(166, 0, 84), function()
		local p = currentPose()
		if not p then return end
		local name = nameInput.Text
		if name == "" then
			local n, used = 1, {}
			for _, q in ipairs(save.presets) do used[q.kind .. q.name] = true end
			while used[edit.kind .. "ท่า " .. n] do n = n + 1 end
			name = "ท่า " .. n
		end
		local entry = { kind = edit.kind, name = name, pose = { p:GetComponents() } }
		local replaced = false
		for i, q in ipairs(save.presets) do -- ชื่อซ้ำ = เซฟทับ
			if q.kind == entry.kind and q.name == entry.name then
				if same(save.auto[edit.kind], q.pose) then save.auto[edit.kind] = { table.unpack(entry.pose) } end
				save.presets[i], replaced = entry, true
			end
		end
		if not replaced then table.insert(save.presets, entry) end
		nameInput.Text = ""
		store()
		render()
	end)
	local exportBtn
	local function export()
		local out, keys = {}, {}
		for k in pairs(save.adj) do keys[k] = true end
		for k in pairs(save.pose) do keys[k] = true end
		for k in pairs(keys) do
			local kind, name = k:match("^(%a+)/(.+)$")
			local e = kind and find(kind, name)
			if e then
				local m, h, grip = cloneWeapon(e)
				local body_, rel = backPose(lp.Character, kind, h, grip, name)
				if body_ then
					out[k] = { adj = save.adj[k], mesh = meshKey(h), body = body_.Name,
						cframe = { adjusted(kind, name, rel, frameOf(BASE[kind], h, grip)):GetComponents() } }
				end
				m:Destroy()
			end
		end
		local text = Http:JSONEncode({ skins = out, presets = save.presets })
		local saved = pcall(function() writefile("skinvisual_poses.json", text) end)
		local copied = pcall(function() setclipboard(text) end)
		exportBtn.Text = (copied and "คัดลอกแล้ว " or "") .. (saved and "บันทึกไฟล์แล้ว" or "บันทึกไฟล์ไม่ได้")
	end
	exportBtn = button("ส่งออกท่าทั้งหมด", presetPage, at(6, 138, 244, 26), function()
		if not pcall(export) then exportBtn.Text = "ส่งออกไม่สำเร็จ" end
	end)

	render = function()
		panel.Size = UDim2.fromOffset(W, edit.mini and SMALL + 4 or FULL)
		body.Visible = not edit.mini
		miniBtn.Text = edit.mini and "+" or "—"
		kindBtn.Text = TH[edit.kind]
		local name, k = save.sel[edit.kind], key()
		local state = not name and ""
			or (save.adj[k] or save.pose[k]) and "\nตั้งท่าเองแล้ว"
			or save.auto[edit.kind] and "\nใช้ท่าอัตโนมัติ" or "\nท่าเริ่มต้น"
		skin.Text = (name or "ยังไม่เลือกสกิน (กด >)") .. state
		for id, b in pairs(tabs) do b.BackgroundColor3 = id == edit.tab and ACTIVE or GREY end
		adjust.Visible, presetPage.Visible = edit.tab ~= "preset", edit.tab == "preset"
		if edit.tab == "preset" then renderList() return end
		local turn = edit.tab ~= "move"
		local a = k and save.adj[k] or {}
		for row = 1, 3 do
			rowName[row].Text = NAMES[edit.tab][row]
			shown[row] = string.format(turn and "%g°" or "%.2f", a[index(row)] or 0)
			values[row].Text = shown[row]
		end
		local steps, chosen = turn and ROT or POS, turn and edit.rot or edit.pos
		local width = math.floor(202 / #steps) - 3
		for i = 1, #ROT do
			chips[i].Visible = steps[i] ~= nil
			if steps[i] then
				chips[i].Position = UDim2.fromOffset(48 + (i - 1) * (width + 3), 104)
				chips[i].Size = UDim2.fromOffset(width, 26)
				chips[i].Text = steps[i] .. (turn and "°" or "")
				chips[i].BackgroundColor3 = i == chosen and ACTIVE or GREY
			end
		end
	end

	local switch = button("จัดท่า", gui, { Size = UDim2.fromOffset(84, 32), Position = UDim2.new(0, 8, 0.4, 38) }, function()
		panel.Visible = not panel.Visible
		win.Visible = false
		render()
	end)
end

env.SkinVisualStop = function()
	alive = false
	pcall(restoreShop)
	RunService:UnbindFromRenderStep("SkinVisual")
	for _, c in ipairs(conns) do c:Disconnect() end
	clearMade()
	clearExtras()
	clearTrail()
	clearPet()
	unhideAll()
	save.sel = {} -- ยังไม่บันทึก ใช้เพื่อคืนไอคอน Tool เดิมเท่านั้น
	pcall(updateHotbar)
	gui:Destroy()
	local inv = lp.PlayerGui:FindFirstChild("inventoryGui")
	if inv then
		for _, d in ipairs(inv:GetDescendants()) do
			if d:IsA("GuiObject") and d:GetAttribute("SV_Hidden") then
				d.Visible = true
				d:SetAttribute("SV_Hidden", nil)
			end
			if d:IsA("GuiObject") and d:GetAttribute("SV_Orig") ~= nil then
				d:SetAttribute("SV_Want", nil)
				d.Visible = d:GetAttribute("SV_Orig")
				d:SetAttribute("SV_Orig", nil)
			end
			if d:IsA("TextLabel") and d:GetAttribute("SV_Text") then
				d.Text = d:GetAttribute("SV_Text")
				d:SetAttribute("SV_Text", nil)
			end
			if d:IsA("GuiObject") and d:GetAttribute("SV_Shown") then
				d.Visible = false
				d:SetAttribute("SV_Shown", nil)
			end
			if d.Name:sub(1, 3) == "SV_" then d:Destroy() end
		end
	end
end

refresh()
show("Knife")
