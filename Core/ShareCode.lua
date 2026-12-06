local addonName, ChatterNatter = ...

--  Share codes
--
--  Turns a settings snapshot into one line of text you can paste to a
--  friend ("CN1!...") and back. The reader is a plain parser for our own
--  format: an imported code is data only, never run as code, and anything
--  malformed is rejected.
--
--  Format (before base64):
--    T / F           true / false
--    n<number>;      number
--    s<len>:<bytes>  string
--    { k v k v ... } table

local ShareCode = {}
ChatterNatter.ShareCode = ShareCode

local HEADER = "CN1!"
local MAX_DEPTH = 12
local MAX_LEN = 400000

--  Serialize
local function Write(out, v, depth)
    if depth > MAX_DEPTH then error("too deep", 0) end
    local t = type(v)
    if t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then error("bad number", 0) end
        out[#out + 1] = "n" .. string.format("%.17g", v) .. ";"
    elseif t == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif t == "table" then
        out[#out + 1] = "{"
        for k, val in pairs(v) do
            local kt, vt = type(k), type(val)
            if (kt == "string" or kt == "number")
                and (vt == "string" or vt == "number" or vt == "boolean" or vt == "table") then
                Write(out, k, depth + 1)
                Write(out, val, depth + 1)
            end
        end
        out[#out + 1] = "}"
    else
        error("unsupported type " .. t, 0)
    end
end

function ShareCode.Serialize(v)
    local out = {}
    Write(out, v, 0)
    return table.concat(out)
end

--  Deserialize
local function Read(s, pos, depth)
    if depth > MAX_DEPTH then error("too deep", 0) end
    local c = s:sub(pos, pos)
    if c == "T" then return true, pos + 1 end
    if c == "F" then return false, pos + 1 end
    if c == "n" then
        local stop = s:find(";", pos + 1, true)
        if not stop then error("bad number", 0) end
        local n = tonumber(s:sub(pos + 1, stop - 1))
        if not n then error("bad number", 0) end
        return n, stop + 1
    end
    if c == "s" then
        local colon = s:find(":", pos + 1, true)
        if not colon then error("bad string", 0) end
        local len = tonumber(s:sub(pos + 1, colon - 1))
        if not len or len < 0 or colon + len > #s then error("bad string", 0) end
        return s:sub(colon + 1, colon + len), colon + len + 1
    end
    if c == "{" then
        local t = {}
        pos = pos + 1
        while true do
            if pos > #s then error("unterminated table", 0) end
            if s:sub(pos, pos) == "}" then return t, pos + 1 end
            local k, v
            k, pos = Read(s, pos, depth + 1)
            if type(k) ~= "string" and type(k) ~= "number" then error("bad key", 0) end
            v, pos = Read(s, pos, depth + 1)
            t[k] = v
        end
    end
    error("unexpected data", 0)
end

function ShareCode.Deserialize(s)
    if type(s) ~= "string" or s == "" then return nil, "empty" end
    local ok, v, pos = pcall(Read, s, 1, 0)
    if not ok then return nil, tostring(v) end
    if pos ~= #s + 1 then return nil, "trailing data" end
    return v
end

--  Base64
local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DECODE = {}
for i = 1, 64 do DECODE[ALPHA:byte(i)] = i - 1 end

local function Encode(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1 = math.floor(n / 262144) % 64
        local c2 = math.floor(n / 4096) % 64
        local c3 = math.floor(n / 64) % 64
        local c4 = n % 64
        out[#out + 1] = ALPHA:sub(c1 + 1, c1 + 1) .. ALPHA:sub(c2 + 1, c2 + 1)
            .. (b and ALPHA:sub(c3 + 1, c3 + 1) or "=")
            .. (c and ALPHA:sub(c4 + 1, c4 + 1) or "=")
    end
    return table.concat(out)
end

local function Decode(text)
    text = text:gsub("[^%w%+/=]", "")
    if #text % 4 ~= 0 then return nil end
    local out = {}
    for i = 1, #text, 4 do
        local q = { text:byte(i, i + 3) }
        local v = {}
        for j = 1, 4 do
            if q[j] == 61 then v[j] = nil
            else
                v[j] = DECODE[q[j]]
                if v[j] == nil then return nil end
            end
        end
        if not (v[1] and v[2]) then return nil end
        local n = v[1] * 262144 + v[2] * 4096 + (v[3] or 0) * 64 + (v[4] or 0)
        out[#out + 1] = string.char(math.floor(n / 65536) % 256)
        if v[3] then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
        if v[4] then out[#out + 1] = string.char(n % 256) end
    end
    return table.concat(out)
end

--  Public
function ShareCode.Encode(value)
    local ok, raw = pcall(ShareCode.Serialize, value)
    if not ok then return nil, raw end
    return HEADER .. Encode(raw)
end

function ShareCode.Decode(code)
    if type(code) ~= "string" then return nil, "Not a ChatterNatter code." end
    code = code:gsub("^%s+", ""):gsub("%s+$", "")
    if #code > MAX_LEN then return nil, "That code is too long." end
    if code:sub(1, #HEADER) ~= HEADER then
        return nil, "That isn't a ChatterNatter settings code (it should start with " .. HEADER .. ")."
    end
    local raw = Decode(code:sub(#HEADER + 1))
    if not raw then return nil, "The code is damaged (copy the whole line)." end
    local value, err = ShareCode.Deserialize(raw)
    if value == nil then return nil, "The code is damaged (" .. tostring(err) .. ")." end
    return value
end

return ShareCode
