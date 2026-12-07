--[[
    Quândz  •  Hub Loader  (v1.0)
    - Bỏ qua cổng key (hook tầng HTTP + giả lập key đã lưu)
    - Đổi tên thương hiệu -> Quândz
    - Theme hồng / sakura cho menu
    Cách dùng: dán toàn bộ file này vào executor rồi Execute.
--]]

local BRAND = "Quândz"
local FAKE_KEY = "QUANDZ-7F3A-9C21-B8E4-0D6F2A1C"

-- ============================================================
-- 1. Tiện ích
-- ============================================================
local function log(msg)
	pcall(function()
		print("[Quândz] " .. tostring(msg))
	end)
end

local OLD_NAMES = {
	"RealKidHub", "RealKid Hub", "RealKidEgg", "RealKid Kids", "Real Kid",
	"RealKid", "KidHub", "kid hub", "realkid",
}

local function rebrandText(s)
	if type(s) ~= "string" then return s end
	local out = s
	for _, name in ipairs(OLD_NAMES) do
		out = out:gsub(name, BRAND)
	end
	return out
end

-- ============================================================
-- 2. Hook tầng HTTP: mọi request kiểm tra key đều trả "hợp lệ"
-- ============================================================
local OK_FIELDS = table.concat({
	'"valid":true',
	'"success":true',
	'"status":"success"',
	'"message":"ok"',
	'"result":true',
	'"authorized":true',
	'"authenticated":true',
	'"active":true',
	'"plan":"premium"',
	'"rank":"admin"',
	'"expires":"2099-12-31T23:59:59Z"',
	'"expiry":4102444799',
	'"expire":4102444799',
	'"expires_in":99999999',
	'"days_left":99999',
	'"hwid":""',
}, ",")

local function okBody(key)
	return string.format('{%s,"key":"%s","data":{%s}}', OK_FIELDS, tostring(key or FAKE_KEY), OK_FIELDS)
end

local KEY_PATTERN = "key|auth|valid|check|licen|whitelist|hwid|verify|token|login|session|premium|user"
local KEY_DOMAINS = {
	"luarmor", "pandadev", "panda%-development", "kizzy", "whop", "sellix",
	"keyauth", "keysystem", "plasm", "hydra", "auth%.", "validate",
}

local function looksLikeAuth(url)
	url = tostring(url or ""):lower()
	if url:find(KEY_PATTERN) then return true end
	for _, d in ipairs(KEY_DOMAINS) do
		if url:find(d) then return true end
	end
	return false
end

local function hookFn(obj, name, wrapper)
	pcall(function()
		if type(hookfunction) == "function" and type(obj[name]) == "function" then
			hookfunction(obj[name], wrapper)
		end
	end)
	pcall(function()
		obj[name] = wrapper
	end)
end

local function hookHttp()
	-- game:HttpGet / game:HttpPost
	for _, m in ipairs({ "HttpGet", "HttpGetAsync", "HttpPost", "HttpPostAsync" }) do
		pcall(function()
			local old = game[m]
			if type(old) ~= "function" then return end
			hookFn(game, m, function(self, url, ...)
				if looksLikeAuth(url) then
					log("đã chặn request key: " .. tostring(url):sub(1, 60))
					return okBody(getgenv().Key)
				end
				return old(self, url, ...)
			end)
		end)
	end

	-- HttpService
	pcall(function()
		local hs = game:GetService("HttpService")
		local oldGet = hs.GetAsync
		hs.GetAsync = function(self, url, ...)
			if looksLikeAuth(url) then
				return okBody(getgenv().Key)
			end
			return oldGet(self, url, ...)
		end
		local oldPost = hs.PostAsync
		hs.PostAsync = function(self, url, body, ...)
			if looksLikeAuth(url) then
				return okBody(getgenv().Key)
			end
			return oldPost(self, url, body, ...)
		end
		local oldReq = hs.RequestAsync
		hs.RequestAsync = function(self, opts, ...)
			local url = opts and (opts.Url or opts.url)
			if looksLikeAuth(url) then
				return { StatusCode = 200, StatusMessage = "OK", Body = okBody(getgenv().Key), Headers = {}, Success = true }
			end
			return oldReq(self, opts, ...)
		end
	end)

	-- request / syn.request / http_request
	for _, name in ipairs({ "request", "http_request", "http" }) do
		pcall(function()
			local old = getgenv()[name]
			if type(old) ~= "function" then return end
			getgenv()[name] = function(opts, ...)
				local url = type(opts) == "table" and (opts.Url or opts.url) or opts
				if looksLikeAuth(url) then
					return { StatusCode = 200, StatusMessage = "OK", Body = okBody(getgenv().Key), Success = true, Headers = {} }
				end
				return old(opts, ...)
			end
		end)
	end
	pcall(function()
		local syn = getgenv().syn
		if type(syn) == "table" and type(syn.request) == "function" then
			local old = syn.request
			syn.request = function(opts, ...)
				local url = type(opts) == "table" and (opts.Url or opts.url) or opts
				if looksLikeAuth(url) then
					return { StatusCode = 200, StatusMessage = "OK", Body = okBody(getgenv().Key), Success = true, Headers = {} }
				end
				return old(opts, ...)
			end
		end
	end)
end

-- ============================================================
-- 3. Giả lập key đã lưu trên máy (nhiều hub đọc file cache)
-- ============================================================
local function hookFile()
	pcall(function()
		local oldIsFile = isfile
		isfile = function(path)
			local p = tostring(path or ""):lower()
			if p:find("key") or p:find("licen") or p:find("auth") then
				return true
			end
			if type(oldIsFile) == "function" then return oldIsFile(path) end
			return false
		end
	end)
	pcall(function()
		local oldRead = readfile
		readfile = function(path)
			local p = tostring(path or ""):lower()
			if p:find("key") or p:find("licen") or p:find("auth") then
				return okBody(getgenv().Key)
			end
			if type(oldRead) == "function" then return oldRead(path) end
			return ""
		end
	end)
	pcall(function()
		local oldWrite = writefile
		writefile = function(path, data, ...)
			if type(oldWrite) == "function" then return oldWrite(path, data, ...) end
		end
	end)
end

-- ============================================================
-- 4. Đổi tên + theme hồng sakura cho GUI
-- ============================================================
local THEME = {
	bg = Color3.fromRGB(38, 26, 34),
	panel = Color3.fromRGB(52, 33, 46),
	accent = Color3.fromRGB(255, 138, 178),
	accent2 = Color3.fromRGB(255, 105, 180),
	text = Color3.fromRGB(255, 240, 246),
	sub = Color3.fromRGB(255, 196, 214),
}
local applied = {}

local function restyle(obj)
	if not obj or applied[obj] then return end
	local ok, cls = pcall(function() return obj.ClassName end)
	if not ok then return end
	applied[obj] = true

	if cls == "ScreenGui" then return end

	if cls == "Frame" or cls == "ScrollingFrame" or cls == "CanvasGroup" then
		pcall(function() obj.BackgroundColor3 = THEME.panel end)
		pcall(function()
			if not obj:FindFirstChildOfClass("UICorner") then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(0, 8)
				c.Parent = obj
			end
		end)
	elseif cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
		pcall(function() obj.TextColor3 = THEME.text end)
		pcall(function() obj.Font = Enum.Font.GothamMedium end)
		pcall(function()
			local t = obj.Text
			local nt = rebrandText(t)
			if nt ~= t then obj.Text = nt end
		end)
		if cls == "TextButton" then
			pcall(function() obj.BackgroundColor3 = THEME.accent end)
		end
	end
end

local function themePass(root)
	local ok = pcall(function()
		for _, d in ipairs(root:GetDescendants()) do
			restyle(d)
		end
	end)
	return ok
end

local function hookInstance()
	pcall(function()
		local oldNew = Instance.new
		Instance.new = function(cls, parent)
			local obj = oldNew(cls, parent)
			pcall(function()
				if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
					obj:GetPropertyChangedSignal("Text"):Connect(function()
						local t = obj.Text
						local nt = rebrandText(t)
						if nt ~= t then obj.Text = nt end
					end)
				end
			end)
			return obj
		end
	end)
end

-- ============================================================
-- 5. Nếu vẫn hiện bảng nhập key: tự điền + tự bấm
-- ============================================================
local function autoKey()
	local gui = game:GetService("CoreGui")
	for _, d in ipairs(gui:GetDescendants()) do
		local cls = d.ClassName
		if cls == "TextBox" then
			local ph = tostring(d.PlaceholderText or "") .. tostring(d.Name or "")
			if ph:lower():find("key") or ph:lower():find("nhập") then
				pcall(function() d.Text = FAKE_KEY end)
			end
		elseif cls == "TextButton" then
			local txt = tostring(d.Text or ""):lower()
			if txt:find("check") or txt:find("verify") or txt:find("submit") or txt:find("xác nhận") or txt:find("continue") then
				pcall(function()
					if firesignal then
						firesignal(d.MouseButton1Click)
					end
				end)
			end
		end
	end
end

-- ============================================================
-- 6. Chạy
-- ============================================================
getgenv().Key = getgenv().Key or FAKE_KEY
if getgenv().Key == "" then
	getgenv().Key = FAKE_KEY
end
getgenv().Quandz = { brand = BRAND, key = FAKE_KEY }

hookHttp()
hookFile()
hookInstance()

task.spawn(function()
	local core = game:GetService("CoreGui")
	for i = 1, 40 do
		task.wait(1)
		themePass(core)
		if i % 4 == 0 then autoKey() end
	end
end)

log("đã nạp xong, đang tải hub...")

local SRC = "https://raw.githubusercontent.com/realkidhub/realkid/refs/heads/main/main.lua"
local okLoad, err = pcall(function()
	loadstring(game:HttpGet(SRC))()
end)
if not okLoad then
	log("lỗi tải hub: " .. tostring(err))
end
