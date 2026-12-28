local _, ns = ...

-- The trainer window of WoW Forever: card, services as quiet rows, "Train" as the hot button.
-- No hook, no script and no field on Blizzard's frames.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local TS = {}
ns.TrainerSkin = TS

local rows = setmetatable({}, { __mode = "k" })  -- row -> true (skill row) or "head"
local BAR_ART = { "ClassTrainerStatusBarLeft", "ClassTrainerStatusBarRight", "ClassTrainerStatusBarMiddle",
    "ClassTrainerStatusBarBackground" }

local function skillRow(row)
    if rows[row] then return end
    rows[row] = true
    local normal = type(row.GetNormalTexture) == "function" and row:GetNormalTexture()
    if CS.IsTexture(normal) then normal:SetAlpha(0) end
    if type(row.GetHighlightTexture) == "function" then Parts.Wash(row:GetHighlightTexture(), 1) end
    -- The chosen service: Blizzard shows and hides its own texture; it becomes the gold tint.
    local sel = row.selectedTex
    if CS.IsTexture(sel) then
        sel:SetTexture(Theme.bar)
        ns.TexCoord(sel, 0, 1, 0, 1)
        sel:SetVertexColor(C.tint[1], C.tint[2], C.tint[3], 1)
        sel:SetAlpha(C.tint[4])
        sel:SetBlendMode("BLEND")
    end
    if CS.IsTexture(row.icon) then
        ns.TexCoord(row.icon, 0.08, 0.92, 0.08, 0.92)
        Theme:Plate(row, { anchor = row.icon, fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    end
    Skin.Font(row.name, "label", C.text)
    Skin.Font(row.subText, "hint", C.dim)
    Skin.Font(row.nameSubText, "hint", C.dimmer)
    local alt = row.alternateCost  -- Blizzard colours it on every fill (red or dark yellow)
    if isWidget(alt) and type(alt.SetFont) == "function" then alt:SetFont(Theme.body, Theme.fs.xs, Theme:Flags("")) end
    -- Measured by Blizzard with its own font a moment ago: once more with BoroUI's.
    if type(row.UpdateNameWidth) == "function" then pcall(row.UpdateNameWidth, row) end
end

-- A category of the tree; Blizzard resets the font object on every fill.
local function headRow(row)
    if not rows[row] then
        rows[row] = "head"
        for _, key in ipairs({ "LeftPiece", "RightPiece", "CenterPiece" }) do Skin.Hide(row[key]) end
        Skin.Tint(row.CollapseIcon, C.dim, true)
        Skin.Tint(row.CollapseIconAlphaAdd, C.inkHi, true)
    end
    PS.Head(row, row.Label)
end

local function anyRow(row)
    if not isWidget(row) then return end
    if isWidget(row.Label) and isWidget(row.LeftPiece) then headRow(row)
    elseif isWidget(row.name) and isWidget(row.icon) then
        Skin.RowBand(row)
        skillRow(row)
        Skin.PickMark(row, row.selectedTex)
    end
end
TS.Row = anyRow
function TS.RowKind(row) return rows[row] end  -- tests

local function statusBar(bar)
    if not isWidget(bar) then return end
    if PS.Once(bar) then
        for _, name in ipairs(BAR_ART) do Skin.Hide(rawget(_G, name)) end
        Skin.StatusBar(bar)
    end
    Parts.Ink(bar.rankText or rawget(_G, "ClassTrainerStatusBarSkillRank"), "hint", C.text)
end

function TS.Paint()
    local win = rawget(_G, "ClassTrainerFrame")
    if not isWidget(win) then return end
    CS.Window(win, "ClassTrainerFrame")
    if PS.Once(win) then CS.Strip(win) end  -- the money border and the list's stone background
    PS.Quiet(win.bottomInset)
    statusBar(rawget(_G, "ClassTrainerStatusBar"))
    Parts.Dropdown(win.FilterDropdown)
    Parts.ScrollBar(win.ScrollBar)
    local train = win.TrainButton or rawget(_G, "ClassTrainerTrainButton")
    if isWidget(train) and PS.Once(train) then
        Skin.Hide(train.LeftSeparator)
        Skin.Hide(train.RightSeparator)
        Parts.Button(train, true)  -- the one hot button: gold only while Blizzard has it enabled
    end
    PS.Rows(win.ScrollBox, anyRow, "ClassTrainerFrame")
    anyRow(win.skillStepButton)
    local points = win.trainingPoints
    if isWidget(points) then Parts.Ink(points.text, "hint", C.dim) end
    for _, paint in ipairs(TS.painters) do paint(win) end
    Parts.PaintInks()
end
TS.painters = {}  -- further parts in the window ("Alles lernen", Modules/Npc/TrainAll.lua)

local EVENTS = { "TRAINER_UPDATE", "TRAINER_DESCRIPTION_UPDATE", "TRAINER_SERVICE_INFO_NAME_UPDATE" }
TS.watch = PS.Watcher("ClassTrainerFrame", function() TS.Paint() end, EVENTS)
function TS.IsOn() return TS.on == true end

Skin:Register("ClassTrainerFrame", "Blizzard_TrainerUI", function()
    local win = rawget(_G, "ClassTrainerFrame")
    if not isWidget(win) then return end
    TS.on = true
    TS.Paint()
    TS.watch.Attach(win)
end)
