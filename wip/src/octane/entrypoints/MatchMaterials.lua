-- Match Materials：把一個 USDZ 模型的材質，套到已選取的其他 USDZ 模型的同名材質 Pin。
-- 用法：先選要接收材質的 USDZ（一個或多個），執行後在視窗選一個來源模型。
-- 來源 Pin 接的是外部材質：目標接上同一顆，之後一起變。
-- 來源 Pin 是收合的內嵌材質：複製一份到目標 Pin，各自獨立。
-- 目標的內嵌材質一律覆蓋，包含已改過的；再次執行就是以來源重新覆蓋一次。
-- 略過：名稱對不上的 Pin、目標已接外部材質的 Pin。
-- 先檢查完才動場景。套用中途失敗不還原，會說明已完成幾個。
-- Docs: wip/docs/工作流程.md
--
-- @description Match Materials
-- @shortcut

-- AI 經 MCP 執行時只交出操作說明，不執行；人從選單或熱鍵執行不受影響。每支腳本同一段，測試會核對。
do
    local SCRIPT_FILE, OPENS_WINDOWS = "MatchMaterials.lua", true
    local own, chunks, outer = debug.getinfo(1, "St"), 0, nil
    for level = 1, 200 do
        local info = debug.getinfo(level, "S")
        if not info then
            break
        end
        if info.what == "main" then
            chunks, outer = chunks + 1, info.source
        end
    end
    local first = type(arg) == "table" and arg[1] or nil
    local by_ai = (chunks > 1 and outer == "=script")
        or ((own.istailcall or own.source == "=script") and type(arg) == "table" and arg[0] == "script")
    if by_ai and (OPENS_WINDOWS or first ~= "quiet") then
        local product = "\\Documents\\LoopFlow\\Rhino to OctaneRender Sync\\lua\\"
        local installed = (os.getenv("USERPROFILE") or "") .. product
        for _, folder in ipairs({ own.source:match("^@(.*[/\\])") or installed, installed }) do
            local show = loadfile(folder .. "..\\ai_guide.lua")
            if show then
                show(folder, SCRIPT_FILE, OPENS_WINDOWS)
                return 2
            end
        end
        print("[LoopFlow R2O] Not run. AI: read AI_GUIDE.md in Documents\\LoopFlow\\Rhino to OctaneRender Sync first.")
        return 2
    end
end

local SCRIPT = "Match Materials"
local UNCHANGED = " Stopped. The scene was not changed."
local MB_ICONERROR = 0x00000010
local MB_ICONINFORMATION = 0x00000040

local _win_ready = false
local function message_box(text, flags)
    print("[" .. SCRIPT .. "] " .. tostring(text))
    local ok_ffi, ffi = pcall(require, "ffi")
    if not ok_ffi or not ffi or ffi.os ~= "Windows" then
        return
    end
    if not _win_ready then
        pcall(function()
            ffi.cdef[[
                typedef void* HWND;
                typedef unsigned int UINT;
                typedef unsigned long DWORD;
                int MultiByteToWideChar(unsigned int, DWORD, const char*, int, wchar_t*, int);
                int MessageBoxW(HWND, const wchar_t*, const wchar_t*, UINT);
            ]]
        end)
        _win_ready = true
    end
    local function to_wide(value)
        local n = ffi.C.MultiByteToWideChar(65001, 0, value, #value, nil, 0)
        if n <= 0 then
            return nil
        end
        local wide = ffi.new("wchar_t[?]", n + 1)
        ffi.C.MultiByteToWideChar(65001, 0, value, #value, wide, n)
        wide[n] = 0
        return wide
    end
    local w_text, w_caption = to_wide(tostring(text)), to_wide(SCRIPT)
    if w_text and w_caption then
        pcall(function()
            ffi.C.MessageBoxW(nil, w_text, w_caption, flags)
        end)
    end
end

local function props_of(item)
    local ok, props = pcall(function()
        return item:getProperties()
    end)
    if ok and type(props) == "table" then
        return props
    end
    return {}
end

-- 回傳模型的材質輸入：依名稱查的表，與數量。不是 USDZ 模型或沒有材質 Pin 則回傳 nil。
local function material_inputs(item)
    local props = props_of(item)
    if not props.isGraph or props.type ~= octane.GT_GEOMETRYARCHIVE then
        return nil
    end
    local by_name, count = {}, 0
    for _, linker in ipairs(item:getInputNodes()) do
        local p = props_of(linker)
        if p.type == octane.NT_IN_MATERIAL and p.name and not by_name[p.name] then
            by_name[p.name] = linker
            count = count + 1
        end
    end
    if count == 0 then
        return nil
    end
    return by_name, count
end

-- Pin 狀態："empty"、"linked"（展開，接外部材質）、"embedded"（收合的內嵌材質）。
local function pin_state(linker)
    local material = linker:getConnectedNode(octane.P_INPUT)
    if not material then
        return "empty", nil
    end
    if props_of(material).pinOwned then
        return "embedded", material
    end
    return "linked", material
end

local function collect_targets()
    local targets, owner = {}, nil
    for _, item in ipairs(octane.project.getSelection() or {}) do
        local inputs = material_inputs(item)
        if inputs then
            local graph = props_of(item).graphOwner
            if not graph then
                return nil, nil, "Could not tell which Node Graph the models belong to." .. UNCHANGED
            end
            if owner and owner ~= graph then
                return nil, nil, "The selected models are in more than one Node Graph." .. UNCHANGED
            end
            owner = graph
            targets[#targets + 1] = { item = item, name = props_of(item).name or "?", inputs = inputs }
        end
    end
    if #targets == 0 then
        return nil, nil, "Select one or more USDZ models to receive materials first." .. UNCHANGED
    end
    return targets, owner
end

-- 同一層、未被選取的 USDZ 模型。已接外部材質較多的排前面。
local function collect_sources(owner, targets)
    local sources = {}
    for _, item in ipairs(owner:getOwnedItems()) do
        local selected = false
        for _, target in ipairs(targets) do
            if target.item == item then
                selected = true
                break
            end
        end
        local inputs = not selected and material_inputs(item)
        if inputs then
            local linked = 0
            for _, linker in pairs(inputs) do
                if pin_state(linker) == "linked" then
                    linked = linked + 1
                end
            end
            sources[#sources + 1] = { item = item, name = props_of(item).name or "?", inputs = inputs, linked = linked }
        end
    end
    table.sort(sources, function(a, b)
        if a.linked ~= b.linked then
            return a.linked > b.linked
        end
        return a.name < b.name
    end)
    return sources
end

-- 單選來源模型。取消或關窗回傳 nil。
local function pick_source(sources, target_count)
    local gui = octane.gui
    local kind = gui.componentType
    local labels = {}
    for i, source in ipairs(sources) do
        labels[i] = source.name .. "  (" .. source.linked .. " linked)"
    end

    local picked, win
    local label = gui.create{
        type = kind.LABEL,
        text = "Copy materials to " .. target_count .. " selected model(s) from:",
        width = 340,
        height = 20,
    }
    local combo = gui.create{
        type = kind.COMBO_BOX,
        items = labels,
        selectedIx = 1,
        width = 340,
        height = 24,
    }
    local ok_button = gui.create{
        type = kind.BUTTON,
        text = "OK",
        width = 80,
        height = 24,
        callback = function()
            picked = sources[combo:getProperties().selectedIx]
            if picked then
                win:closeWindow()
            end
        end,
    }
    local cancel_button = gui.create{
        type = kind.BUTTON,
        text = "Cancel",
        width = 80,
        height = 24,
        callback = function()
            picked = nil
            win:closeWindow()
        end,
    }
    local buttons = gui.create{
        type = kind.GROUP,
        rows = 1,
        cols = 2,
        children = { ok_button, cancel_button },
        border = false,
        padding = { 4 },
        inset = { 0 },
    }
    local layout = gui.create{
        type = kind.GROUP,
        rows = 3,
        cols = 1,
        children = { label, combo, buttons },
        border = false,
        padding = { 6 },
        inset = { 10 },
    }
    win = gui.create{
        type = kind.WINDOW,
        text = SCRIPT,
        width = layout:getProperties().width,
        height = layout:getProperties().height,
        children = { layout },
    }
    win:showWindow()
    return picked
end

-- 只讀取與檢查，不改場景。
local function build_plan(source, targets)
    local actions, kept = {}, 0
    for _, target in ipairs(targets) do
        for name, linker in pairs(target.inputs) do
            local from = source.inputs[name]
            local from_state, material
            if from then
                from_state, material = pin_state(from)
            end
            if material then
                if pin_state(linker) == "linked" then
                    kept = kept + 1
                else
                    local link = from_state == "linked"
                    if link and not linker:canConnectTo(octane.P_INPUT, material, true) then
                        return nil, '"' .. name .. '" cannot be connected to "' .. target.name .. '".' .. UNCHANGED
                    end
                    actions[#actions + 1] = { linker = linker, material = material, link = link, name = name, target = target.name }
                end
            end
        end
    end
    return actions, kept
end

local function apply_action(action)
    local ok = pcall(function()
        if action.link then
            action.linker:connectTo(octane.P_INPUT, action.material)
        else
            action.linker:copyFrom(octane.P_INPUT, action.material)
        end
    end)
    if not ok then
        return false
    end
    -- 讀回確認：外部材質要是同一顆；複製的要是同類型的內嵌材質。
    local now = action.linker:getConnectedNode(octane.P_INPUT)
    if not now then
        return false
    end
    if action.link then
        return now == action.material
    end
    local p = props_of(now)
    return p.pinOwned == true and p.type == props_of(action.material).type
end

local function main()
    local targets, owner, err = collect_targets()
    if not targets then
        return message_box(err, MB_ICONERROR)
    end
    local sources = collect_sources(owner, targets)
    if #sources == 0 then
        return message_box("No other USDZ model in this Node Graph can be the source. Leave the source model unselected." .. UNCHANGED, MB_ICONERROR)
    end
    local source = pick_source(sources, #targets)
    if not source then
        print("[" .. SCRIPT .. "] Cancelled.")
        return
    end
    local actions, kept = build_plan(source, targets)
    if not actions then
        return message_box(kept, MB_ICONERROR)
    end

    local linked, copied = 0, 0
    for _, action in ipairs(actions) do
        if not apply_action(action) then
            return message_box(
                'Stopped at "' .. action.name .. '" on "' .. action.target .. '". Completed '
                    .. (linked + copied) .. " of " .. #actions .. ". Nothing was undone.",
                MB_ICONERROR
            )
        end
        if action.link then
            linked = linked + 1
        else
            copied = copied + 1
        end
    end
    message_box(
        "Source: " .. source.name
            .. "\nModels: " .. #targets
            .. "\n\nLinked (shared): " .. linked
            .. "\nCopied (independent): " .. copied
            .. "\nKept (already linked): " .. kept,
        MB_ICONINFORMATION
    )
end

main()
