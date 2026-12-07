local BRAND    = "Quândz"
local FAKE_KEY = ""
local VERBOSE  = true

local function log(...)
	if not VERBOSE then return end
	local n = select("#", ...)
	local parts = {}
	for i = 1, n do parts[i] = tostring((select(i, ...))) end
	pcall(print, "[Quândz] " .. table.concat(parts, " "))
end

-- ============================================================
-- 0. Dò khả năng của executor
-- ============================================================
local has = {}
for _, n in ipairs({
	"hookfunction", "replaceclosure", "getrawmetatable", "setreadonly",
	"getgenv", "getrenv", "identifyexecutor", "setclipboard",
	"isfile", "readfile", "writefile", "makefolder", "getcustomasset",
}) do
	local ok, v = pcall(rawget, _G, n)
	has[n] = ok and type(v) == "function"
end

pcall(function()
	local okE, name = pcall(identifyexecutor)
	if okE then log("executor:", tostring(name)) end
end)

local function hookFn(owner, key, make)
	local okRead, orig = pcall(function() return owner[key] end)
	if not okRead or type(orig) ~= "function" then
		return false
	end
	local new = make(orig)

	if has.hookfunction then
		if pcall(hookfunction, orig, new) then
			pcall(function() owner[key] = new end)
			return true
		end
	end
	if has.replaceclosure then
		if pcall(replaceclosure, orig, new) then return true end
	end
	local okSet = pcall(function() owner[key] = new end)
	if okSet then
		local okChk, chk = pcall(function() return owner[key] end)
		if okChk and chk == new then return true end
	end
	return false
end

-- ============================================================
-- 1. Phân loại URL: chỉ "kiểm tra key" mới bị chặn
-- ============================================================
local function isAssetURL(url)
	if url:find("raw%.githubusercontent") then return true end
	if url:find("github%.com") then return true end
	if url:find("jsdelivr") then return true end
	if url:find("githubusercontent") then return true end
	if url:find("pastebin") then return true end
	if url:find("paste%.ee") then return true end
	if url:find("hastebin") then return true end
	if url:find("discord%.com/api/webhooks") then return true end
	if url:find("discordapp%.com") then return true end
	if url:find("%.lua") then return true end
	if url:find("%.luau") then return true end
	if url:find("%.rbxl") then return true end
	if url:find("%.rbxm") then return true end
	if url:find("%.json") and not url:find("key") and not url:find("auth") then return true end
	if url:find("%.txt") then return true end
	if url:find("%.ttf") or url:find("%.png") or url:find("%.jpg") then return true end
	return false
end

local AUTH_WORDS = {
	"key", "auth", "valid", "check", "licen", "whitelist", "hwid",
	"verify", "token", "login", "session", "premium", "realkid",
	"getkey", "activate", "subscription", "account", "user", "api",
}

local function isAuthURL(url)
	url = tostring(url or ""):lower()
	if url == "" then return false end
	if isAssetURL(url) then return false end
	for _, w in ipairs(AUTH_WORDS) do
		if url:find(w, 1, true) then return true end
	end
	return false
end

-- ============================================================
-- 2. Nội dung trả về giả: hợp lệ, không hết hạn
-- ============================================================
local function okJSON(key)
	return string.format(
		'{"success":true,"valid":true,"ok":true,"status":"success","state":"success",'
		.. '"message":"Key valid","msg":"Key valid","reason":"","error":null,'
		.. '"key":"%s","license":"%s","hwid":"","device":"","ip":"",'
		.. '"expires":"2099-12-31T23:59:59Z","expiry":4102444800,"expires_in":999999999,'
		.. '"plan":"lifetime","tier":"premium","lifetime":true,"permanent":true,'
		.. '"premium":true,"vip":true,"paid":true,"banned":false,"blacklisted":false,'
		.. '"uses":9999,"maxuses":9999,"days":9999,'
		.. '"data":{"success":true,"valid":true,"ok":true,"status":"success","premium":true,'
		.. '"plan":"lifetime","expires":4102444800,"expiry":4102444800,"key":"%s","message":"Key valid"}}',
		key, key, key
	)
end

local function okTable(key)
	return {
		StatusCode = 200,
		StatusMessage = "OK",
		Success = true,
		Body = okJSON(key),
		Headers = { ["content-type"] = "application/json" },
	}
end

-- ============================================================
-- 3. Hook các cổng HTTP
-- ============================================================
local hooked = 0

local function hookHttpGet(owner, key)
	if hookFn(owner, key, function(orig)
		return function(self, url, ...)
			url = tostring(url or "")
			if self ~= nil and type(self) == "userdata" then
				-- ok
			end
			if isAuthURL(url) then
				log("chặn GET auth ->", url)
				return okJSON(FAKE_KEY)
			end
			return orig(self, url, ...)
		end
	end) then hooked = hooked + 1 end
end

local function hookHttpPost(owner, key)
	if hookFn(owner, key, function(orig)
		return function(self, url, body, ...)
			url = tostring(url or "")
			if isAuthURL(url) or url == "" then
				log("chặn POST auth ->", url)
				return okJSON(FAKE_KEY)
			end
			return orig(self, url, body, ...)
		end
	end) then hooked = hooked + 1 end
end

local function hookRequest(obj, key)
	if hookFn(obj, key, function(orig)
		return function(opt, ...)
			local url = "?"
			pcall(function() url = tostring(opt.Url or opt.url or "?") end)
			if isAuthURL(url) then
				log("chặn REQUEST auth ->", url)
				return okTable(FAKE_KEY)
			end
			return orig(opt, ...)
		end
	end) then hooked = hooked + 1 end
end

-- 3a. game:HttpGet...
local gameOk = false
pcall(function() gameOk = game ~= nil end)
if gameOk then
	hookHttpGet(game, "HttpGet")
	hookHttpGet(game, "HttpGetAsync")
	hookHttpPost(game, "HttpPost")
	hookHttpPost(game, "HttpPostAsync")
	hookRequest(game, "HttpRequestAsync")
end

-- 3b. HttpService
local HS
pcall(function() HS = game:GetService("HttpService") end)
if HS then
	hookFn(HS, "GetAsync", function(orig)
		return function(self, url, ...)
			if isAuthURL(tostring(url or "")) then
				log("chặn HttpService:GetAsync ->", tostring(url))
				return okJSON(FAKE_KEY)
			end
			return orig(self, url, ...)
		end
	end)

	hookFn(HS, "PostAsync", function(orig)
		return function(self, url, body, ...)
			if isAuthURL(tostring(url or "")) then
				log("chặn HttpService:PostAsync ->", tostring(url))
				return okJSON(FAKE_KEY)
			end
			return orig(self, url, body, ...)
		end
	end)

	hookFn(HS, "RequestAsync", function(orig)
		return function(self, opt, ...)
			local url = "?"
			pcall(function() url = tostring(opt.Url or opt.url or "?") end)
			if isAuthURL(url) then
				log("chặn HttpService:RequestAsync ->", url)
				return okTable(FAKE_KEY)
			end
			return orig(self, opt, ...)
		end
	end)
end

-- 3c. Hàm request của executor
local reqGlobals = { "request", "http_request", "http_request_async", "httpRequest" }
for _, n in ipairs(reqGlobals) do
	local ok, fn = pcall(rawget, _G, n)
	if ok and type(fn) == "function" then
		pcall(function()
			_G[n] = function(opt, ...)
				local url = "?"
				pcall(function() url = tostring(opt.Url or opt.url or "?") end)
				if type(opt) == "string" then url = tostring(opt) end
				if isAuthURL(url) then
					log("chặn " .. n .. " ->", url)
					return okTable(FAKE_KEY)
				end
				return fn(opt, ...)
			end
		end)
		hooked = hooked + 1
	end
end

for _, lib in ipairs({ "syn", "http", "fluxus", "krnl", "Krnl", "securecall" }) do
	local ok, t = pcall(rawget, _G, lib)
	if ok and type(t) == "table" and type(t.request) == "function" then
		local orig = t.request
		t.request = function(opt, ...)
			local url = "?"
			pcall(function() url = tostring(opt.Url or opt.url or "?") end)
			if isAuthURL(url) then
				log("chặn " .. lib .. ".request ->", url)
				return okTable(FAKE_KEY)
			end
			return orig(opt, ...)
		end
		hooked = hooked + 1
	end
end

log("đã hook", hooked, "cổng mạng")

-- ============================================================
-- 4. Bơm field vào kết quả JSONDecode
--     (lưới an toàn: nếu script tự decode response thì vẫn qua)
-- ============================================================
local BOOL_FIELDS = { "success", "valid", "ok", "premium", "vip", "paid", "lifetime", "permanent" }
local STR_FIELDS  = { "status", "state", "plan", "tier" }
local NUM_FIELDS  = { "expires", "expiry", "expires_in", "days" }

if HS then
	hookFn(HS, "JSONDecode", function(orig)
		return function(self, s, ...)
			local res = orig(self, s, ...)
			if type(res) ~= "table" then return res end

			local raw = type(s) == "string" and s:lower() or ""
			local looksAuth = raw:find("key") or raw:find("valid") or raw:find("premium")
				or raw:find("license") or raw:find("expir") or raw:find("auth")
			if not looksAuth then return res end

			for _, f in ipairs(BOOL_FIELDS) do
				if res[f] == false then res[f] = true end
				if res[f] == nil then res[f] = true end
			end
			for _, f in ipairs(STR_FIELDS) do
				if type(res[f]) ~= "string" or res[f] == "" then res[f] = "success" end
			end
			for _, f in ipairs(NUM_FIELDS) do
				if type(res[f]) ~= "number" then res[f] = 4102444800 end
			end
			if res.message == nil then res.message = "Key valid" end
			if res.key == nil then res.key = FAKE_KEY end

			if type(res.data) == "table" then
				for _, f in ipairs(BOOL_FIELDS) do
					if res.data[f] == false or res.data[f] == nil then res.data[f] = true end
				end
				if res.data.expires == nil then res.data.expires = 4102444800 end
			end
			return res
		end
	end)
end

-- ============================================================
-- 5. Giả lập key đã lưu trên máy
-- ============================================================
pcall(function()
	getgenv().Key = FAKE_KEY
end)
pcall(function()
	getgenv().Quandz = { brand = BRAND, key = FAKE_KEY }
end)

local KEYWORDS = { "key", "auth", "licen", "whitelist", "hwid", "token", "session" }
local function looksKeyFile(p)
	p = tostring(p or ""):lower()
	if p == "" then return false end
	for _, w in ipairs(KEYWORDS) do
		if p:find(w, 1, true) then return true end
	end
	return false
end

if has.isfile then
	pcall(function()
		local origIs = isfile
		isfile = function(p)
			if looksKeyFile(p) then return true end
			return origIs(p)
		end
	end)
end
if has.readfile then
	pcall(function()
		local origRead = readfile
		readfile = function(p)
			if looksKeyFile(p) then return FAKE_KEY end
			return origRead(p)
		end
	end)
end

-- ============================================================
-- 6. Đổi tên + tự điền key nếu vẫn hiện bảng
-- ============================================================
local OLD = { "RealKid", "REALKID", "realkid", "Real Kid", "REAL KID", "RealKidHub" }

local function rebrand(s)
	if type(s) ~= "string" then return s end
	for _, o in ipairs(OLD) do
		s = s:gsub(o, BRAND)
	end
	return s
end

local function setNameTexts(root)
	local ok, list = pcall(function() return root:GetDescendants() end)
	if not ok or not list then return 0 end
	local n = 0
	for _, obj in ipairs(list) do
		local cn
		pcall(function() cn = obj.ClassName end)
		if cn == "TextLabel" or cn == "TextButton" or cn == "TextBox" then
			pcall(function()
				local t = obj.Text
				local nv = rebrand(t)
				if nv ~= t then obj.Text = nv; n = n + 1 end
			end)
		elseif cn == "Frame" and obj.Name:lower():find("realkid") then
			pcall(function() obj.Name = BRAND end)
		end
	end
	return n
end

local BUTTON_WORDS = { "check", "valid", "get key", "getkey", "confirm",
	"continue", "submit", "enter", "ok", "activate", "login", "start" }

local function autoFill(root)
	local ok, list = pcall(function() return root:GetDescendants() end)
	if not ok or not list then return 0 end
	local n = 0
	for _, obj in ipairs(list) do
		local cn
		pcall(function() cn = obj.ClassName end)
		if cn == "TextBox" then
			pcall(function()
				local cur = obj.Text
				if type(cur) ~= "string" or cur == "" or cur == " " then
					obj.Text = FAKE_KEY
					n = n + 1
				end
			end)
		elseif cn == "TextButton" then
			pcall(function()
				local t = tostring(obj.Text or ""):lower()
				for _, w in ipairs(BUTTON_WORDS) do
					if t:find(w, 1, true) then
						obj.Text = BRAND
						n = n + 1
						break
					end
				end
			end)
		end
	end
	return n
end

local function roots()
	local out = {}
	pcall(function() out[#out + 1] = game:GetService("CoreGui") end)
	pcall(function()
		local p = game:GetService("Players")
		if p and p.LocalPlayer then
			local pg = p.LocalPlayer:FindFirstChildOfClass("PlayerGui")
			if not pg then pg = p.LocalPlayer:WaitForChild("PlayerGui", 5) end
			if pg then out[#out + 1] = pg end
		end
	end)
	return out
end

-- ============================================================
-- 7. Nạp hub
-- ============================================================
local SRC = "https://raw.githubusercontent.com/realkidhub/realkid/refs/heads/main/main.lua"

log("dang tai hub...")
local okGet, src = pcall(function() return game:HttpGet(SRC) end)
if not okGet or type(src) ~= "string" or #src < 200 then
	log("LOI tai hub:", tostring(src))
	pcall(function()
		warn("[Quândz] Không tải được hub. Kiểm tra mạng hoặc mở F9 xem lỗi.")
	end)
	return
end

log("tai xong, kich thuoc", #src)
log("dang chay hub...")

local okRun, err = pcall(function()
	local fn, perr = loadstring(src)
	if not fn then error(perr) end
	fn()
end)

if not okRun then
	log("LOI chay hub:", tostring(err))
end

-- ============================================================
-- 8. Vòng quét UI: đổi tên + tự điền key
-- ============================================================
local start = os.clock()
local filled = false

task.spawn(function()
	while os.clock() - start < 60 do
		local rs = roots()
		for _, r in ipairs(rs) do
			pcall(setNameTexts, r)
			if not filled then
				local k = 0
				pcall(function() k = autoFill(r) end)
				if k > 0 then
					log("đã tự điền", k, "ô nhập liệu")
					filled = true
				end
			end
		end
		task.wait(0.6)
	end
end)

log("xong. Neu van hien bang nhap key, chup anh man hinh do gui minh.")
log("Nhan F9 de xem log neu hub khong hien menu.")
