-- My quests on the compass: for each quest in my log, the nearest place that moves it along.
--   finished: where it is handed in (?)      unfinished: the nearest creature, thing on the ground or drop it still needs
-- With Questie installed its data is asked (ours fills what it lacks); without it, or until it has loaded, ours is used
-- (data\*.lua, the same set Forever Lazy uses). A quest with no known place (most things inside dungeons) is left out.
local ADDON, ns = ...
local addon = ns.addon

local Q = {}
addon.Quests = Q

local MAX_SOURCES = 40          -- creatures looked at for one dropped item
local MAX_SPOTS = 600           -- places kept for one objective

--------------------------------------------------------------------------------
-- Where the facts come from
--------------------------------------------------------------------------------
-- "ready", "loading" or "none" (not installed, or switched off in my options)
function Q.QuestieState()
    local db = addon.GetDB()
    if (db and db.useQuestie == false) or not _G.QuestieLoader then return "none" end
    local q = _G.Questie
    if q and q.API and q.API.isReady ~= nil then return q.API.isReady and "ready" or "loading" end
    return (q and q.started) and "ready" or "loading"
end

local function Source()
    if Q.QuestieState() ~= "ready" then return nil end
    local real = ns.data.Module("QuestieDB")
    if not (real and real.QueryQuestSingle and real.QuestPointers) then return nil end
    return ns.data.Facade(real)
end

local QUERY = { quests = "QueryQuestSingle", npcs = "QueryNPCSingle", objects = "QueryObjectSingle", items = "QueryItemSingle" }

local function Field(kind, id, field)
    local source = Source()
    local ask = source and source[QUERY[kind]]
    if ask then
        local ok, v = pcall(ask, id, field)
        if ok and v ~= nil then return v end
    end
    return ns.data.Field(kind, id, field)
end

-- the zone map behind one of the data's area numbers
local function MapOf(areaId)
    local zones = ns.dataset.zones
    local map = zones and zones.areaToMap and zones.areaToMap[areaId]
    if map or Q.QuestieState() ~= "ready" then return map end
    local z = ns.data.Module("ZoneDB")
    local ok, v = pcall(function() return z and z:GetUiMapIdByAreaId(areaId) end)
    return ok and v or nil
end

--------------------------------------------------------------------------------
-- Places
--------------------------------------------------------------------------------
local function AddSpawns(list, spawns)
    if type(spawns) ~= "table" then return end
    local hbd = ns.api.hbd
    if not hbd then return end
    for areaId, coords in pairs(spawns) do
        local map = MapOf(areaId)
        if map and type(coords) == "table" then
            for _, c in ipairs(coords) do
                local x, y = c[1], c[2]
                if x and y and x >= 0 and y >= 0 and #list < MAX_SPOTS then
                    local wx, wy, inst = hbd:GetWorldCoordinatesFromZone(x / 100, y / 100, map)
                    if wx then list[#list + 1] = { instance = inst, x = wx, y = wy } end
                end
            end
        end
    end
end

local function AddFrom(list, kind, ids)
    if type(ids) ~= "table" then return end
    local n = 0
    for _, id in pairs(ids) do
        n = n + 1
        if n > MAX_SOURCES then break end
        AddSpawns(list, Field(kind, id, "spawns"))
    end
end

-- what each objective of a quest points at, in the order the data lists them (creatures, objects, items, kill credit)
function Q.Refs(qid)
    local out = {}
    local o = Field("quests", qid, "objectives")
    if type(o) ~= "table" then return out end
    for _, e in ipairs(o[1] or {}) do if e[1] then out[#out + 1] = { store = "npcs", ids = { e[1] } } end end
    for _, e in ipairs(o[2] or {}) do if e[1] then out[#out + 1] = { store = "objects", ids = { e[1] } } end end
    for _, e in ipairs(o[3] or {}) do if e[1] then out[#out + 1] = { store = "items", ids = { e[1] } } end end
    for _, e in ipairs(o[5] or {}) do
        local ids = type(e[1]) == "table" and e[1] or (e[1] and { e[1] })
        if ids then out[#out + 1] = { store = "npcs", ids = ids } end
    end
    return out
end

-- the places behind one objective, worked out once
local cache, finishCache = {}, {}
function Q.Spots(ref)
    local key = ref.store .. ":" .. table.concat(ref.ids, ",")
    if cache[key] then return cache[key] end
    local list = {}
    if ref.store == "items" then
        for _, id in ipairs(ref.ids) do
            AddFrom(list, "objects", Field("items", id, "objectDrops"))
            AddFrom(list, "npcs", Field("items", id, "npcDrops"))
        end
    else
        AddFrom(list, ref.store, ref.ids)
    end
    cache[key] = list
    return list
end

local function FinishSpots(qid)
    if finishCache[qid] then return finishCache[qid] end
    local list = {}
    local by = Field("quests", qid, "finishedBy")
    if type(by) == "table" then
        AddFrom(list, "npcs", by[1])
        AddFrom(list, "objects", by[2])
    end
    finishCache[qid] = list
    return list
end

-- which of the quest's things an objective is about: by name in its text, else by position
local function RefFor(refs, objectives, i, o)
    local text = (o.text or ""):lower()
    for _, r in ipairs(refs) do
        local name = Field(r.store, r.ids[1], "name")
        if name and text:find(name:lower(), 1, true) then return r end
    end
    if #objectives == #refs then return refs[i] end
    return nil
end

--------------------------------------------------------------------------------
-- My log
--------------------------------------------------------------------------------
-- what my log wants right now: { { id, title, done, line, spots }, ... }. Worked out again only when the log changes
local wanted, targetsAt, targets
function Q.Dirty() wanted, targets = nil, nil end
-- the data source changed: forget the places too
function Q.Reset() cache, finishCache = {}, {}; Q.Dirty() end

function Q.Wanted()
    if wanted then return wanted end
    wanted = {}
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return wanted end
    for i = 1, (C_QuestLog.GetNumQuestLogEntries() or 0) do
        local ok, info = pcall(C_QuestLog.GetInfo, i)
        if ok and type(info) == "table" and not info.isHeader and info.questID then
            local id, title = info.questID, info.title or ("quest " .. info.questID)
            local done = false
            if C_QuestLog.IsComplete then
                local okC, v = pcall(C_QuestLog.IsComplete, id)
                done = okC and v and true or false
            end
            if done then
                local spots = FinishSpots(id)
                if #spots > 0 then wanted[#wanted + 1] = { id = id, title = title, done = true, line = "Ready to hand in", spots = spots } end
            else
                local okO, objectives = pcall(C_QuestLog.GetQuestObjectives, id)
                local refs = Q.Refs(id)
                if okO and type(objectives) == "table" and #refs > 0 then
                    for n, o in ipairs(objectives) do
                        local ref = not o.finished and RefFor(refs, objectives, n, o)
                        local spots = ref and Q.Spots(ref)
                        if spots and #spots > 0 then
                            wanted[#wanted + 1] = { id = id, title = title, done = false, line = o.text or "", spots = spots }
                        end
                    end
                end
            end
        end
    end
    return wanted
end

-- the quest I focused in Questie's tracker, else the one the game is tracking on top
function Q.Focused()
    local q = _G.Questie
    local f = q and q.db and q.db.char and q.db.char.TrackerFocus
    if type(f) == "string" then f = tonumber(f:match("^%d+")) end       -- one objective: "quest objective"
    if type(f) == "number" and f > 0 then return f end
    if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        local ok, id = pcall(C_SuperTrack.GetSuperTrackedQuestID)
        if ok and type(id) == "number" and id > 0 then return id end
    end
    return nil
end

local function Nearest(spots, pinst, px, py)
    local best, bd
    for _, s in ipairs(spots) do
        if s.instance == pinst then
            local d = (s.x - px) ^ 2 + (s.y - py) ^ 2
            if not bd or d < bd then best, bd = s, d end
        end
    end
    return best, bd
end

-- one place for each quest (its nearest open objective): the focused quest first, then nearest first
-- { { instance, x, y, title, line, done, id, dist (squared), focused }, ... }
function Q.Targets(pinst, px, py)
    local focus = Q.Focused()
    local per = {}
    for _, w in ipairs(Q.Wanted()) do
        local s, d = Nearest(w.spots, pinst, px, py)
        if s and (not per[w.id] or d < per[w.id].dist) then
            per[w.id] = { instance = s.instance, x = s.x, y = s.y, title = w.title, line = w.line, done = w.done, id = w.id,
                          dist = d, focused = w.id == focus }
        end
    end
    local out = {}
    for _, v in pairs(per) do out[#out + 1] = v end
    table.sort(out, function(a, b)
        if a.focused ~= b.focused then return a.focused end
        if a.dist ~= b.dist then return a.dist < b.dist end
        return a.id < b.id
    end)
    return out
end

-- the same, but looked up at most twice a second (a full log has thousands of places to measure)
function Q.TargetsNow(pinst, px, py, now)
    if not targets or now - targetsAt >= 0.5 then
        targets, targetsAt = Q.Targets(pinst, px, py), now
    end
    return targets
end
