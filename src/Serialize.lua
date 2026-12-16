-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Settings as text
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end

-------------------------------------------------------------------------------
-- Settings as text (profile export / import)
--
--   lib.Serialize(value)   -> text: a Lua table constructor with sorted keys
--   lib.Deserialize(text)  -> value, or nil and "damaged"
--   lib.Encode(tag, value) -> "TAG:" .. text
--   lib.Decode(tag, text)  -> value, or nil and "other" (no "TAG:" at the
--                             start) or "damaged"
--
-- Deserialize is a parser, not loadstring: it reads tables, strings,
-- numbers, true, false and nil, and nothing else. A pasted text can't run
-- code. Values that are not data (functions, frames) and loops back to a
-- table already written are left out.
-------------------------------------------------------------------------------
local MAX_DEPTH = 100

local function KeyOrder(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == "number" or ta == "string" then return a < b end
    return tostring(a) < tostring(b)
end

local function WriteNumber(v, out)
    if v ~= v then
        out[#out + 1] = "nil"
    elseif v == math.huge then
        out[#out + 1] = "1e999"
    elseif v == -math.huge then
        out[#out + 1] = "-1e999"
    else
        out[#out + 1] = ("%.14g"):format(v)
    end
end

local function IsData(v)
    local t = type(v)
    return t == "table" or t == "string" or t == "number" or t == "boolean"
end

local function Write(v, out, open)
    local t = type(v)
    if t == "table" then
        if open[v] then out[#out + 1] = "nil" return end
        open[v] = true
        out[#out + 1] = "{"
        local keys = {}
        for k, x in pairs(v) do
            local kt = type(k)
            if (kt == "string" or kt == "boolean" or (kt == "number" and k == k)) and IsData(x) then
                keys[#keys + 1] = k
            end
        end
        table.sort(keys, KeyOrder)
        for _, k in ipairs(keys) do
            out[#out + 1] = "["
            Write(k, out, open)
            out[#out + 1] = "]="
            Write(v[k], out, open)
            out[#out + 1] = ","
        end
        out[#out + 1] = "}"
        open[v] = nil
    elseif t == "string" then
        -- %q breaks a line with a backslash and the line break: "\n" keeps
        -- the text on one line
        out[#out + 1] = (("%q"):format(v):gsub("\n", "n"))
    elseif t == "number" then
        WriteNumber(v, out)
    elseif t == "boolean" then
        out[#out + 1] = v and "true" or "false"
    else
        out[#out + 1] = "nil"
    end
end

function lib.Serialize(value)
    local out = {}
    Write(value, out, {})
    return table.concat(out)
end

local ESCAPES = { a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v",
    ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }

-- The parser: s is the text, pos the next character to read. Each Read*
-- returns the value and the position after it, or raises "damaged".
local function Fail() error("damaged", 0) end

local function Skip(s, pos)
    return s:find("[^%s]", pos) or #s + 1
end

local function ReadString(s, pos)
    local quote = s:sub(pos, pos)
    local parts, i = {}, pos + 1
    while true do
        local j = s:find("[\\\n" .. quote .. "]", i)
        if not j then Fail() end
        local c = s:sub(j, j)
        parts[#parts + 1] = s:sub(i, j - 1)
        if c == quote then
            return table.concat(parts), j + 1
        elseif c == "\n" then
            Fail()
        end
        -- an escape
        local e = s:sub(j + 1, j + 1)
        if ESCAPES[e] then
            parts[#parts + 1] = ESCAPES[e]
            i = j + 2
        else
            local digits = s:match("^%d%d?%d?", j + 1)
            if not digits or tonumber(digits) > 255 then Fail() end
            parts[#parts + 1] = string.char(tonumber(digits))
            i = j + 1 + #digits
        end
    end
end

local function ReadNumber(s, pos)
    -- the whole token (digits, letters, dots), and the exponent's sign
    local text = s:match("^%-?[%d%.][%w%.]*", pos)
    if text and text:match("[eE]$") then
        local exp = s:match("^[%+%-]%d+", pos + #text)
        if exp then text = text .. exp end
    end
    local n = text and tonumber(text)
    if not n then Fail() end
    return n, pos + #text
end

local WORDS = { ["true"] = true, ["false"] = false, inf = math.huge }

local ReadValue

local function ReadTable(s, pos, depth)
    if depth > MAX_DEPTH then Fail() end
    local t, n = {}, 0
    pos = Skip(s, pos + 1)
    while s:sub(pos, pos) ~= "}" do
        local c = s:sub(pos, pos)
        local key, value
        if c == "" then Fail() end
        if c == "[" then
            key, pos = ReadValue(s, Skip(s, pos + 1), depth + 1)
            pos = Skip(s, pos)
            if s:sub(pos, pos) ~= "]" then Fail() end
            pos = Skip(s, pos + 1)
            if s:sub(pos, pos) ~= "=" then Fail() end
            value, pos = ReadValue(s, Skip(s, pos + 1), depth + 1)
            if key == nil or key ~= key then Fail() end
        else
            local name = s:match("^[%a_][%w_]*", pos)
            local after = name and Skip(s, pos + #name)
            if name and s:sub(after, after) == "=" and s:sub(after + 1, after + 1) ~= "=" then
                key = name
                value, pos = ReadValue(s, Skip(s, after + 1), depth + 1)
            else
                n = n + 1
                key = n
                value, pos = ReadValue(s, pos, depth + 1)
            end
        end
        t[key] = value
        pos = Skip(s, pos)
        local sep = s:sub(pos, pos)
        if sep == "," or sep == ";" then
            pos = Skip(s, pos + 1)
        elseif sep ~= "}" then
            Fail()
        end
    end
    return t, pos + 1
end

function ReadValue(s, pos, depth)
    local c = s:sub(pos, pos)
    if c == "{" then return ReadTable(s, pos, depth) end
    if c == '"' or c == "'" then return ReadString(s, pos) end
    if c == "-" and s:match("^%-inf", pos) and not s:match("^%-inf[%w_]", pos) then
        return -math.huge, pos + 4
    end
    if c:match("[%d%.%-]") then return ReadNumber(s, pos) end
    local word = s:match("^[%a_][%w_]*", pos)
    if word == "nil" then return nil, pos + 3 end
    if word and WORDS[word] ~= nil then return WORDS[word], pos + #word end
    Fail()
end

function lib.Deserialize(text)
    if type(text) ~= "string" then return nil, "damaged" end
    local ok, value, pos = pcall(ReadValue, text, Skip(text, 1), 1)
    if not ok or Skip(text, pos) <= #text then return nil, "damaged" end
    return value
end

function lib.Encode(tag, value)
    return tag .. ":" .. lib.Serialize(value)
end

function lib.Decode(tag, text)
    local body = type(text) == "string" and text:match("^%s*(.-)%s*$")
    if not body or body:sub(1, #tag + 1) ~= tag .. ":" then return nil, "other" end
    return lib.Deserialize(body:sub(#tag + 2))
end
