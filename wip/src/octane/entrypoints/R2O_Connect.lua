-- R2O 2.0 Connect：依名稱把 USD 接到還沒接幾何的 Scatter。
-- 名稱：Rhino 圖層 `R2O::Base::Chair` → Scatter `R2O_Point_R2O__Base__Chair` → `Chair.usdz`。
-- 先用 R2O_Point 圖表裡既有的同名 USD 節點（材質接線都在），沒有才從資料夾載入。
-- 資料夾預設是 .ocs 旁邊的 USD。已接好的 Scatter 一律不動。不存場景。
-- 由 AI 執行時把 arg[1] 設成 "quiet"：不開視窗，回傳 0／1；arg[2] 可指定 USD 資料夾。
-- Docs: wip/docs/工作流程.md
--
-- @description R2O Connect
-- @shortcut

local SCRIPT = "R2O Connect"
local QUIET = type(arg) == "table" and arg[1] == "quiet"
local USD_FOLDER = QUIET and arg[2] ~= "" and arg[2] or nil
local GRAPH_NAME = "R2O_Point"
local SCATTER_PREFIX = "R2O_Point_"
local ROOT_PREFIX = "R2O__"
local USD_OFFSET_Y = 300

local function report(text, is_error)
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
    ffi.C.MessageBoxW(nil, wide(text), wide(SCRIPT), is_error and 0x10 or 0x40)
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
            .. " non-English characters. Move the project to a folder with an English path."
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

local function main()
    local graph = find_graph()
    if not graph then
        report("No " .. GRAPH_NAME .. " graph in this scene. Run R2O_Point.lua first.", true)
        return 1
    end
    local folder = USD_FOLDER
    if not folder then
        local scene = tostring(octane.project.getCurrentProject() or "")
        local parent = scene:match("^(.*)[/\\][^/\\]+$")
        folder = parent and (parent .. "\\USD")
    end
    folder = folder and folder:gsub("/", "\\"):gsub("\\+$", "")

    local scatters, assets = contents(graph)
    local linked, loaded, already, problems = {}, {}, 0, {}
    for _, scatter in ipairs(scatters) do
        if scatter.node:getConnectedNode(octane.P_GEOMETRY) then
            already = already + 1
        else
            local names = candidates(scatter.name)
            local asset, reason, used
            for _, name in ipairs(names) do
                asset = assets[name:lower()]
                if not asset and folder then
                    local file = folder .. "\\" .. name .. ".usdz"
                    if octane.file.exists(file) then
                        asset, reason = load_asset(graph, name, file, scatter)
                        if asset then
                            assets[name:lower()] = asset
                            loaded[#loaded + 1] = name
                        end
                    end
                end
                if asset or reason then
                    used = name
                    break
                end
            end
            local output = asset and geometry_output(asset)
            if output then
                scatter.node:connectTo(octane.P_GEOMETRY, output)
                linked[#linked + 1] = used
            elseif asset then
                problems[#problems + 1] = used .. ": the USD node has no geometry. Check its file."
            else
                problems[#problems + 1] = reason or ((names[#names] or scatter.name) .. ": no USD found.")
            end
        end
    end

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
        lines[#lines + 1] = folder and ("USD folder: " .. folder) or "Save the scene first, so the USD folder next to it can be found."
    end
    report(table.concat(lines, "\n"), #problems > 0)
    return #problems > 0 and 1 or 0
end

return main()
