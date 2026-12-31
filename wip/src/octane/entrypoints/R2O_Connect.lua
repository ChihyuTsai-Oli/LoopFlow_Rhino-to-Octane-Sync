-- R2O 2.0 Connect：依名稱把 USD 接到還沒接幾何的 Scatter。
-- 名稱：Rhino 圖層 `R2O::Base::Chair` → Scatter `R2O_Point_R2O__Base__Chair` → `Chair.usdz`。
-- 先用 R2O_Point 圖表裡既有的同名 USD 節點（材質接線都在），沒有才從資料夾載入。
-- 資料夾：.ocs 旁邊的 USD，再來是 R2O_Point 圖表裡既有 USD 所在的資料夾（選過一次就會跟著場景記住）。
-- 都找得到就不問；一個資料夾都沒有時直接請使用者選；有缺檔時在結果視窗詢問，預設是不選。
-- 已接好的 Scatter 一律不動。不存場景。
-- 由 AI 執行時把 arg[1] 設成 "quiet"：不開視窗，回傳 0／1；arg[2] 可指定最先找的 USD 資料夾。
-- Docs: wip/docs/工作流程.md
--
-- @description R2O Connect
-- @shortcut

-- AI 經 MCP 執行時只交出操作說明，不執行；人從選單或熱鍵執行不受影響。每支腳本同一段，測試會核對。
do
    local SCRIPT_FILE, OPENS_WINDOWS = "R2O_Connect.lua", false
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

local SCRIPT = "R2O Connect"
local QUIET = type(arg) == "table" and arg[1] == "quiet"
local USD_FOLDER = QUIET and arg[2] ~= "" and arg[2] or nil
local GRAPH_NAME = "R2O_Point"
local SCATTER_PREFIX = "R2O_Point_"
local ROOT_PREFIX = "R2O__"
local USD_OFFSET_Y = 300

-- 回傳按下的按鈕；沒有開視窗時回傳 nil。
local function show(text, flags)
    print("[" .. SCRIPT .. "] " .. text)
    if QUIET then
        return
    end
    local ok, ffi = pcall(require, "ffi")
    if not ok or not ffi or ffi.os ~= "Windows" then
        return
    end
    for _, decl in ipairs({
        "typedef void* HWND;",
        "typedef unsigned long DWORD;",
        "typedef unsigned int UINT;",
        "int MultiByteToWideChar(unsigned int, DWORD, const char*, int, wchar_t*, int);",
        "int MessageBoxW(HWND, const wchar_t*, const wchar_t*, UINT);",
    }) do
        pcall(ffi.cdef, decl)
    end
    local function wide(value)
        local n = ffi.C.MultiByteToWideChar(65001, 0, value, #value, nil, 0)
        local buffer = ffi.new("wchar_t[?]", n + 1)
        ffi.C.MultiByteToWideChar(65001, 0, value, #value, buffer, n)
        buffer[n] = 0
        return buffer
    end
    return ffi.C.MessageBoxW(nil, wide(text), wide(SCRIPT), flags)
end

local function report(text, is_error)
    show(text, is_error and 0x10 or 0x40)
end

-- Yes／No，預設 No：直接按 Enter 就結束。
local function ask(text)
    return show(text, 0x4 + 0x30 + 0x100) == 6
end

local function clean_folder(folder)
    folder = tostring(folder or ""):gsub("/", "\\"):gsub("\\+$", "")
    return folder ~= "" and folder or nil
end

local function pick_folder(names, start)
    local dialog = octane.gui.showDialog({
        type = octane.gui.dialogType.FILE_DIALOG,
        title = "Select the USD folder for: " .. table.concat(names, ", "),
        browseDirectory = true,
        save = false,
        path = start or "",
    })
    return clean_folder(dialog and dialog.result)
end

-- 與 ToolBox 的 usd_safe_name 相同：只留英文、數字、底線；數字開頭加底線。
local function safe_name(name)
    -- 一個中文字算一個字元，先收成一個底線
    local text = name:gsub("[\194-\244][\128-\191]*", "_"):gsub("[^%w_]", "_")
    return text:match("^%d") and ("_" .. text) or text
end

-- 圖層名稱本身可能含 `__`，所以由長到短逐一比對。
local function candidates(scatter_name)
    local rest = scatter_name:sub(#SCATTER_PREFIX + 1)
    if rest:sub(1, #ROOT_PREFIX) == ROOT_PREFIX then
        rest = rest:sub(#ROOT_PREFIX + 1)
    end
    local names = {}
    while rest and rest ~= "" do
        names[#names + 1] = safe_name(rest)
        rest = rest:match("__(.+)$") and rest:gsub("^.-__", "", 1) or nil
    end
    return names
end

local function geometry_output(asset)
    for _, linker in ipairs(asset:getOutputNodes()) do
        if linker:getProperties().type == octane.NT_OUT_GEOMETRY then
            return linker
        end
    end
end

local function find_graph()
    for _, item in ipairs(octane.project.getSceneGraph():findItemsByName(GRAPH_NAME, false) or {}) do
        if item:getProperties().isGraph then
            return item
        end
    end
end

local function contents(graph)
    local scatters, assets = {}, {}
    for _, item in ipairs(graph:getOwnedItems()) do
        local props = item:getProperties()
        if props.isGraph and props.type == octane.GT_GEOMETRYARCHIVE then
            local file = tostring(item:getAttribute(octane.A_FILENAME) or "")
            local stem = file:match("([^/\\]+)%.[^./\\]+$")
            -- 節點可能被改名，檔名也算；同名時以節點名稱為準
            if stem and not assets[stem:lower()] then
                assets[stem:lower()] = item
            end
            assets[props.name:lower()] = item
        elseif not props.isGraph and props.type == octane.NT_GEO_SCATTER
            and props.name:sub(1, #SCATTER_PREFIX) == SCATTER_PREFIX then
            scatters[#scatters + 1] = { node = item, name = props.name, position = props.position }
        end
    end
    table.sort(scatters, function(a, b) return a.name < b.name end)
    return scatters, assets
end

local function load_asset(graph, name, file, scatter)
    -- OctaneRender 2027.1 從含中文的路徑載入 USDZ 會讓腳本直接中斷，pcall 也接不住。
    if file:find("[\128-\255]") then
        return nil, name .. ": OctaneRender 2027.1 cannot load a USDZ from a path with Chinese or other"
            .. " non-English characters. Move the USD files to a folder with an English path."
    end
    local at = scatter.position or { 100, 200 }
    local asset = octane.nodegraph.create{
        type = octane.GT_GEOMETRYARCHIVE,
        name = name,
        graphOwner = graph,
        position = { at[1], at[2] + USD_OFFSET_Y },
    }
    asset:setAttribute(octane.A_FILENAME, file, true)
    if not geometry_output(asset) then
        asset:destroy()
        return nil, name .. ": could not load " .. file
    end
    return asset
end

-- 由前到後找；不存在的資料夾不列入。
local function search_folders(scene_folder, assets)
    local folders, seen = {}, {}
    local function add(folder)
        folder = clean_folder(folder)
        if folder and not seen[folder:lower()] and octane.file.isDirectory(folder) then
            seen[folder:lower()] = true
            folders[#folders + 1] = folder
        end
    end
    add(USD_FOLDER)
    add(scene_folder and (scene_folder .. "\\USD"))
    local used = {}
    for _, asset in pairs(assets) do
        used[#used + 1] = tostring(asset:getAttribute(octane.A_FILENAME) or ""):match("^(.*)[/\\][^/\\]+$")
    end
    table.sort(used)
    for _, folder in ipairs(used) do
        add(folder)
    end
    return folders
end

local function find_asset(graph, scatter, names, folders, assets, loaded)
    local reason
    for _, name in ipairs(names) do
        if assets[name:lower()] then
            return assets[name:lower()], name
        end
        for _, folder in ipairs(folders) do
            local file = folder .. "\\" .. name .. ".usdz"
            if octane.file.exists(file) then
                local asset, why = load_asset(graph, name, file, scatter)
                if asset then
                    assets[name:lower()] = asset
                    loaded[#loaded + 1] = name
                    return asset, name
                end
                reason = reason or why
            end
        end
    end
    return nil, nil, reason
end

local function main()
    local graph = find_graph()
    if not graph then
        report("No " .. GRAPH_NAME .. " graph in this scene. Run R2O_Point.lua first.", true)
        return 1
    end
    local scene_folder = tostring(octane.project.getCurrentProject() or ""):match("^(.*)[/\\][^/\\]+$")
    local scatters, assets = contents(graph)
    local folders = search_folders(scene_folder, assets)
    local waiting, already = {}, 0
    for _, scatter in ipairs(scatters) do
        if scatter.node:getConnectedNode(octane.P_GEOMETRY) then
            already = already + 1
        else
            waiting[#waiting + 1] = scatter
        end
    end

    local linked, loaded, problems, missing = {}, {}, {}, {}
    local function connect()
        local left = {}
        problems, missing = {}, {}
        for _, scatter in ipairs(waiting) do
            local names = candidates(scatter.name)
            local short = names[#names] or scatter.name
            local asset, used, reason = find_asset(graph, scatter, names, folders, assets, loaded)
            local output = asset and geometry_output(asset)
            if output then
                scatter.node:connectTo(octane.P_GEOMETRY, output)
                linked[#linked + 1] = used
            else
                left[#left + 1] = scatter
                if asset then
                    problems[#problems + 1] = used .. ": the USD node has no geometry. Check its file."
                else
                    missing[#missing + 1] = short
                    problems[#problems + 1] = reason or (short .. ": no USD found.")
                end
            end
        end
        waiting = left
    end

    local function summary()
        local lines = { "Connected " .. #linked .. ", already connected " .. already .. ", not connected " .. #problems .. "." }
        if #linked > 0 then
            lines[#lines + 1] = "Connected: " .. table.concat(linked, ", ")
        end
        if #loaded > 0 then
            lines[#lines + 1] = "Newly loaded: " .. table.concat(loaded, ", ") .. ". These use the materials inside the USD."
        end
        for _, text in ipairs(problems) do
            lines[#lines + 1] = text
        end
        if #problems > 0 then
            if #folders > 0 then
                lines[#lines + 1] = "Searched: " .. table.concat(folders, "; ")
            elseif scene_folder then
                lines[#lines + 1] = "No USD folder found next to the scene."
            else
                lines[#lines + 1] = "Save the scene first, so the USD folder next to it can be found."
            end
        end
        return table.concat(lines, "\n")
    end

    connect()
    -- 沒有任何資料夾可找時不必先問，直接開選擇視窗。
    local asked = #folders > 0
    while #missing > 0 and not QUIET do
        if asked and not ask(summary() .. "\n\nSelect another USD folder?") then
            return 1
        end
        local picked = pick_folder(missing, folders[1] or scene_folder)
        if not picked then
            if asked then
                return 1
            end
            break
        end
        asked = true
        for index = #folders, 1, -1 do
            if folders[index]:lower() == picked:lower() then
                table.remove(folders, index)
            end
        end
        table.insert(folders, 1, picked)
        connect()
    end
    report(summary(), #problems > 0)
    return #problems > 0 and 1 or 0
end

return main()
