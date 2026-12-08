-- Eagle Eye Range: while Eagle Eye is channeled, the world map shows how far the eye can go.
--
-- The spell's own range is 50,000 yards, but on Forever the eye is cancelled once it is about
-- 1,600 yards from your character (measured in game from several spots and directions). The
-- client offers no way to read where the eye is or which ground point is under the cursor, so
-- this works on the world map instead: a ring at the limit around you, and the distance from you
-- to the map cursor, in red once it is out of reach.

local EAGLE_EYE = 6197
local DEFAULT_LIMIT = 1600 -- yards
local SEGMENTS = 72        -- straight lines making up the ring
local UPDATE_INTERVAL = 0.05

local db
local channeling, testing, debugging = false, false, false
local ring, label
local lines = {}

local function isActive() return channeling or testing end

-- World position (continent, x, y in yards) of a point on a map, given as 0-1 fractions.
local function worldPos(mapID, x, y)
  local continent, pos = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
  if continent and pos then
    local wx, wy = pos:GetXY()
    return continent, wx, wy
  end
end

local function distance(x1, y1, x2, y2)
  return ((x1 - x2) ^ 2 + (y1 - y2) ^ 2) ^ 0.5
end

-- Width and height of a map in yards, whichever way the world axes run.
local function mapYards(mapID)
  local c0, x0, y0 = worldPos(mapID, 0, 0)
  local c1, x1, y1 = worldPos(mapID, 1, 0)
  local c2, x2, y2 = worldPos(mapID, 0, 1)
  if not (c0 and c1 and c2) then return end
  local w, h = distance(x0, y0, x1, y1), distance(x0, y0, x2, y2)
  if w > 0 and h > 0 then return w, h end
end

-- The player's world position, and their position on the map being viewed (may lie outside 0-1
-- when looking at a neighbouring zone).
local function playerPositions(mapID)
  local best = C_Map.GetBestMapForUnit("player")
  local p = best and C_Map.GetPlayerMapPosition(best, "player")
  if not p then return end
  local continent, wx, wy = worldPos(best, p:GetXY())
  if not continent then return end
  local mx, my
  local onMap = C_Map.GetPlayerMapPosition(mapID, "player")
  if onMap then
    mx, my = onMap:GetXY()
  else
    local _, pos = C_Map.GetMapPosFromWorldPos(continent, CreateVector2D(wx, wy), mapID)
    if pos then mx, my = pos:GetXY() end
  end
  return continent, wx, wy, mx, my
end

-- Map pins live around frame level 2000, the explored-area art among them. The ring goes at the
-- zone highlight's level: above the map art, fog and quest areas, below every icon.
local RING_LAYER = "PIN_FRAME_LEVEL_MAP_HIGHLIGHT"
local FALLBACK_LEVEL = 2010

local function ringLevel()
  local manager = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
  return manager and manager:GetValidFrameLevel(RING_LAYER) or FALLBACK_LEVEL
end

local function createOverlay()
  local canvas = WorldMapFrame.ScrollContainer.Child
  ring = CreateFrame("Frame", nil, canvas)
  ring:SetAllPoints(canvas)
  ring:SetFrameLevel(ringLevel())

  label = CreateFrame("Frame", nil, WorldMapFrame)
  label:SetFrameStrata("TOOLTIP")
  label:SetSize(10, 10)
  label.bg = label:CreateTexture(nil, "BACKGROUND")
  label.bg:SetColorTexture(0, 0, 0, 0.65)
  label.text = label:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  -- the text starts at the label's spot right of the cursor (centred there, a long red label reached
  -- back over the cursor and looked as if it were inside the ring)
  label.text:SetPoint("BOTTOMLEFT")
  label.bg:SetPoint("TOPLEFT", label.text, -5, 4)
  label.bg:SetPoint("BOTTOMRIGHT", label.text, 5, -4)
  label:Hide()
end

local function hideRing()
  if ring then ring:Hide() end
end

-- An ellipse on the canvas: a circle in yards, stretched by the map's proportions.
local function drawRing(cx, cy, rx, ry)
  local w, h = ring:GetSize()
  local scroll = WorldMapFrame.ScrollContainer
  local scale = scroll.GetCanvasScale and scroll:GetCanvasScale() or 1
  local thickness = 2 / (scale > 0 and scale or 1) -- about 2 pixels at any zoom
  local px, py
  for i = 0, SEGMENTS do
    local a = i / SEGMENTS * 2 * math.pi
    local x, y = (cx + rx * math.cos(a)) * w, (cy + ry * math.sin(a)) * h
    if i > 0 then
      local line = lines[i]
      if not line then
        line = ring:CreateLine(nil, "OVERLAY")
        line:SetColorTexture(1, 0.2, 0.2, 0.9)
        lines[i] = line
      end
      line:SetThickness(thickness)
      line:SetStartPoint("TOPLEFT", ring, px, -py)
      line:SetEndPoint("TOPLEFT", ring, x, -y)
    end
    px, py = x, y
  end
  ring:Show()
end

local function updateLabel(mapID, continent, wx, wy)
  if not WorldMapFrame.ScrollContainer:IsMouseOver() then
    label:Hide()
    return
  end
  local cx, cy = WorldMapFrame:GetNormalizedCursorPosition()
  local c, x, y = worldPos(mapID, cx, cy)
  if not c or c ~= continent then
    label:Hide()
    return
  end
  local yards = math.floor(distance(wx, wy, x, y) + 0.5)
  local text = BreakUpLargeNumbers(yards) .. " yd"
  if yards > db.limit then
    label.text:SetText("|cffff3333" .. text .. " - out of Eagle Eye range|r")
  else
    label.text:SetText(text)
  end
  local mx, my = GetCursorPosition()
  local s = label:GetEffectiveScale()
  label:ClearAllPoints()
  label:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", mx / s + 18, my / s + 10)
  label:Show()
end

local lastWhy -- debug: why the ring was last not drawn (printed once per change)
local function why(reason)
  if reason ~= lastWhy and debugging and reason then
    print("|cff88ccffEagle Eye Range|r: map: " .. reason)
  end
  lastWhy = reason
end

local function update()
  if not (WorldMapFrame and WorldMapFrame:IsShown()) then
    why(nil)
    hideRing()
    if label then label:Hide() end
    return
  end
  if not ring then createOverlay() end
  local mapID = WorldMapFrame:GetMapID()
  local continent, wx, wy, mx, my
  if mapID then continent, wx, wy, mx, my = playerPositions(mapID) end
  if not continent then
    why(("no player position on map %s (best map %s)"):format(tostring(mapID),
      tostring(C_Map.GetBestMapForUnit("player"))))
    hideRing()
    label:Hide()
    return
  end
  local mapW, mapH = mapYards(mapID)
  if mapW and mx then
    why(("ring drawn on map %s"):format(tostring(mapID)))
    drawRing(mx, my, db.limit / mapW, db.limit / mapH)
  else
    why(("map %s has no size in yards"):format(tostring(mapID)))
    hideRing()
  end
  updateLabel(mapID, continent, wx, wy)
end

local driver = CreateFrame("Frame")
local elapsed = 0

local function onUpdate(_, dt)
  elapsed = elapsed + dt
  if elapsed < UPDATE_INTERVAL then return end
  elapsed = 0
  update()
end

local function refreshActive()
  if isActive() then
    elapsed = UPDATE_INTERVAL -- draw on the next frame
    driver:SetScript("OnUpdate", onUpdate)
  else
    driver:SetScript("OnUpdate", nil)
    hideRing()
    if label then label:Hide() end
  end
end

local function say(text) print("|cff88ccffEagle Eye Range|r: " .. text) end

-- a == b, false when the client hides either (a secret value can't be compared)
local function same(a, b)
  local ok, eq = pcall(function() return a ~= nil and a == b end)
  return ok and eq
end

-- The client's (localized) name of Eagle Eye, to match a cast whose ID isn't 6197
local function eagleEyeName()
  local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(EAGLE_EYE)
  if not name and GetSpellInfo then name = GetSpellInfo(EAGLE_EYE) end
  return name
end

local function isEagleEye(spellID, name)
  return same(spellID, EAGLE_EYE) or same(name, eagleEyeName())
end

-- Whether the eye is up now: a channel of it, or (should the client give it as a buff) its aura
local function eyeActive()
  local name, _, _, _, _, _, _, channelID = UnitChannelInfo("player")
  if isEagleEye(channelID, name) then return true end
  if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, EAGLE_EYE)
    if ok and aura then return true end
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    local eye = eagleEyeName()
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", eye, "HELPFUL")
    if eye and ok and aura then return true end
  end
  return false
end

driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
for _, e in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_START",
    "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_STOP", "UNIT_AURA" }) do
  pcall(driver.RegisterUnitEvent, driver, e, "player")
end
driver:SetScript("OnEvent", function(_, event, arg1, _, spellID)
  if event == "ADDON_LOADED" then
    if arg1 == "EagleEyeRange" then
      EagleEyeRangeDB = EagleEyeRangeDB or {}
      db = EagleEyeRangeDB
      db.limit = tonumber(db.limit) or DEFAULT_LIMIT
    end
    return
  end
  local was = channeling
  if event == "UNIT_SPELLCAST_CHANNEL_START" and isEagleEye(spellID) then
    channeling = true
  else
    -- A recast stops the old eye and starts the new one in the same frame, so ask the client
    -- what is up now instead of assuming the eye is gone.
    channeling = eyeActive()
  end
  if debugging and (event ~= "UNIT_AURA" or was ~= channeling) then
    local cname, _, _, _, _, _, _, cid = UnitChannelInfo("player")
    say(("%s spell=%s | channel: %s (%s) | eye up: %s"):format(event, tostring(spellID), tostring(cname),
      tostring(cid), tostring(channeling)))
  end
  if was ~= channeling or event == "PLAYER_ENTERING_WORLD" then refreshActive() end
end)

SLASH_EAGLEEYERANGE1 = "/eer"
SlashCmdList.EAGLEEYERANGE = function(msg)
  msg = strtrim(msg or ""):lower()
  local yards = tonumber(msg)
  if yards and yards > 0 then
    db.limit = math.floor(yards)
    print(("Eagle Eye Range: limit set to %s yards."):format(BreakUpLargeNumbers(db.limit)))
  elseif msg == "reset" then
    db.limit = DEFAULT_LIMIT
    print(("Eagle Eye Range: limit reset to %s yards."):format(BreakUpLargeNumbers(db.limit)))
  elseif msg == "test" then
    testing = not testing
    print("Eagle Eye Range: map overlay " .. (testing and "shown without Eagle Eye (/eer test again to stop)." or "back to Eagle Eye only."))
    refreshActive()
  elseif msg == "debug" then
    debugging = not debugging
    say(debugging and ("debug on: cast Eagle Eye and open the map; each spell event is printed here. (Eagle Eye is %s / %s here.) /eer debug again to stop.")
      :format(tostring(EAGLE_EYE), tostring(eagleEyeName())) or "debug off.")
  else
    print(("Eagle Eye Range: limit %s yards. /eer <yards> to change it, /eer reset, /eer test to show the map overlay without casting, /eer debug to see what the game reports."):format(BreakUpLargeNumbers(db.limit)))
  end
end
