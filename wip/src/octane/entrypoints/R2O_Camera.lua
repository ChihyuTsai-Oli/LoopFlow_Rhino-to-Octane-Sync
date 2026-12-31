-- R2O 2.0 Camera：認專案 → live/camera.json → 唯一 Render Target 接上的相機。
-- 跑一次腳本／Ctrl+Q 套用一次即結束（Octane Lua 無法在不鎖 UI 的情況下輪詢）。
-- 由 AI 執行時把 arg[1] 設成 "quiet"：不開視窗，回傳 0（成功）或 1（失敗）。
-- arg[2] 可指定 Render Target 名稱；沒指定時維持原規則，不猜。
-- 禁止把同步檔當 Lua 程式執行。Docs: wip/docs/工作流程.md
--
-- @description R2O Camera
-- @shortcut Ctrl + Q

-- AI 經 MCP 執行時只交出操作說明，不執行；人從選單或熱鍵執行不受影響。每支腳本同一段，測試會核對。
do
    local SCRIPT_FILE, OPENS_WINDOWS = "R2O_Camera.lua", false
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

local QUIET = type(arg) == "table" and arg[1] == "quiet"
local TARGET_NAME = QUIET and arg[2] ~= "" and arg[2] or nil
local POINTER_REL = "/LoopFlow/R2O/current_project.json"

-- ── 純資料 JSON（不執行程式）──────────────────────────────────────────

local function json_error(msg, i)
    error(msg .. " at index " .. tostring(i))
end

local function decode_json(text)
    local i = 1
    local n = #text

    local function peek()
        return text:sub(i, i)
    end

    local function skip()
        while i <= n and text:sub(i, i):match("[ \t\r\n]") do
            i = i + 1
        end
    end

    local parse_value

    local function parse_string()
        if peek() ~= '"' then
            json_error("expected string", i)
        end
        i = i + 1
        local out = {}
        while i <= n do
            local c = text:sub(i, i)
            if c == '"' then
                i = i + 1
                return table.concat(out)
            end
            if c == "\\" then
                local nch = text:sub(i + 1, i + 1)
                i = i + 2
                local map = {
                    ['"'] = '"',
                    ["\\"] = "\\",
                    ["/"] = "/",
                    b = "\b",
                    f = "\f",
                    n = "\n",
                    r = "\r",
                    t = "\t",
                }
                if nch == "u" then
                    local hex = text:sub(i, i + 3)
                    i = i + 4
                    local code = tonumber(hex, 16) or 0
                    if code < 128 then
                        out[#out + 1] = string.char(code)
                    elseif code < 2048 then
                        out[#out + 1] = string.char(192 + math.floor(code / 64), 128 + (code % 64))
                    else
                        out[#out + 1] = string.char(
                            224 + math.floor(code / 4096),
                            128 + (math.floor(code / 64) % 64),
                            128 + (code % 64)
                        )
                    end
                else
                    out[#out + 1] = map[nch] or nch
                end
            else
                out[#out + 1] = c
                i = i + 1
            end
        end
        json_error("unterminated string", i)
    end

    local function parse_number()
        local s, e = text:find("^-?%d+%.?%d*[eE]?[+-]?%d*", i)
        if not s then
            json_error("expected number", i)
        end
        local token = text:sub(s, e)
        i = e + 1
        return tonumber(token)
    end

    local function parse_array()
        i = i + 1
        skip()
        local arr = {}
        if peek() == "]" then
            i = i + 1
            return arr
        end
        while true do
            arr[#arr + 1] = parse_value()
            skip()
            local c = peek()
            if c == "]" then
                i = i + 1
                return arr
            end
            if c ~= "," then
                json_error("expected comma or ]", i)
            end
            i = i + 1
            skip()
        end
    end

    local function parse_object()
        i = i + 1
        skip()
        local obj = {}
        if peek() == "}" then
            i = i + 1
            return obj
        end
        while true do
            skip()
            local key = parse_string()
            skip()
            if peek() ~= ":" then
                json_error("expected colon", i)
            end
            i = i + 1
            skip()
            obj[key] = parse_value()
            skip()
            local c = peek()
            if c == "}" then
                i = i + 1
                return obj
            end
            if c ~= "," then
                json_error("expected comma or }", i)
            end
            i = i + 1
        end
    end

    parse_value = function()
        skip()
        local c = peek()
        if c == '"' then
            return parse_string()
        end
        if c == "{" then
            return parse_object()
        end
        if c == "[" then
            return parse_array()
        end
        if c == "-" or c:match("%d") then
            return parse_number()
        end
        if text:sub(i, i + 3) == "true" then
            i = i + 4
            return true
        end
        if text:sub(i, i + 4) == "false" then
            i = i + 5
            return false
        end
        if text:sub(i, i + 3) == "null" then
            i = i + 4
            return nil
        end
        json_error("unexpected value", i)
    end

    if text:sub(1, 3) == "\239\187\191" then
        i = 4
    end
    local value = parse_value()
    skip()
    return value
end

-- ── 路徑／檔案（Windows 中文路徑：先 8.3，再 CreateFileW）────────────

local function appdata_path(rel)
    local appdata = os.getenv("APPDATA") or ""
    appdata = appdata:gsub("\\", "/"):gsub("/+$", "")
    return appdata .. rel
end

local function pointer_path()
    return appdata_path(POINTER_REL)
end

local function join_path(root, rel)
    root = tostring(root or ""):gsub("\\", "/"):gsub("/+$", "")
    rel = tostring(rel or ""):gsub("\\", "/"):gsub("^/+", "")
    return root .. "/" .. rel
end

local function read_file_stdio(path)
    local f, err = io.open(path, "rb")
    if not f then
        return nil, err
    end
    local data = f:read("*a")
    f:close()
    return data
end

local _win_ready = false
local function ensure_win_ffi()
    local ok, ffi = pcall(require, "ffi")
    if not ok or not ffi or ffi.os ~= "Windows" then
        return nil, "win32 ffi unavailable"
    end
    if not _win_ready then
        local cdef_ok = pcall(function()
            ffi.cdef[[
                typedef void* HANDLE;
                typedef void* HWND;
                typedef unsigned long DWORD;
                typedef unsigned int UINT;
                typedef int BOOL;
                int MultiByteToWideChar(unsigned int, DWORD, const char*, int, wchar_t*, int);
                HANDLE CreateFileW(const wchar_t*, DWORD, DWORD, void*, DWORD, DWORD, HANDLE);
                BOOL ReadFile(HANDLE, void*, DWORD, DWORD*, void*);
                BOOL CloseHandle(HANDLE);
                DWORD GetFileSize(HANDLE, DWORD*);
                int MessageBoxW(HWND, const wchar_t*, const wchar_t*, UINT);
            ]]
        end)
        if not cdef_ok then
            return nil, "win32 cdef failed"
        end
        _win_ready = true
    end
    return ffi
end

local function read_file_win32(path)
    local ffi, err = ensure_win_ffi()
    if not ffi then
        return nil, err
    end
    local winpath = tostring(path or ""):gsub("/", "\\")
    local n = ffi.C.MultiByteToWideChar(65001, 0, winpath, #winpath, nil, 0)
    if n <= 0 then
        return nil, "utf16 convert failed"
    end
    local wpath = ffi.new("wchar_t[?]", n + 1)
    ffi.C.MultiByteToWideChar(65001, 0, winpath, #winpath, wpath, n)
    wpath[n] = 0
    local generic_read = ffi.cast("DWORD", 0x80000000)
    local share = ffi.cast("DWORD", 7)
    local open_existing = ffi.cast("DWORD", 3)
    local handle = ffi.C.CreateFileW(wpath, generic_read, share, nil, open_existing, 0x80, nil)
    if handle == nil or handle == ffi.cast("HANDLE", ffi.cast("intptr_t", -1)) then
        return nil, "CreateFileW failed"
    end
    local size = tonumber(ffi.C.GetFileSize(handle, nil))
    if not size or size < 0 or size > 4000000 then
        ffi.C.CloseHandle(handle)
        return nil, "bad file size"
    end
    if size == 0 then
        ffi.C.CloseHandle(handle)
        return ""
    end
    local buf = ffi.new("uint8_t[?]", size)
    local readn = ffi.new("DWORD[1]")
    local ok_read = ffi.C.ReadFile(handle, buf, size, readn, nil)
    ffi.C.CloseHandle(handle)
    if ok_read == 0 then
        return nil, "ReadFile failed"
    end
    return ffi.string(buf, tonumber(readn[0]))
end

local function read_file(path)
    local data, err = read_file_stdio(path)
    if data then
        return data
    end
    local win, win_err = read_file_win32(path)
    if win then
        return win
    end
    return nil, err or win_err
end

local function message_box(text)
    print("[R2O Camera] " .. tostring(text))
    if QUIET then
        return
    end
    local ffi = ensure_win_ffi()
    if not ffi then
        return
    end
    local body = tostring(text or "")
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
    local w_text = to_wide(body)
    local w_caption = to_wide("R2O Camera")
    if w_text and w_caption then
        ffi.C.MessageBoxW(nil, w_text, w_caption, 0)
    end
end

-- ── 指標與 camera.json ───────────────────────────────────────────────

-- 先認 .ocs 旁邊的專案，換案子時才不會套到別案的資料；旁邊沒有才用最近從 Rhino 送出的專案。
local function scene_config_root()
    local ok, scene = pcall(octane.project.getCurrentProject)
    local folder = ok and type(scene) == "string" and scene:match("^(.*)[/\\][^/\\]+$")
    local root = folder and join_path(folder, "_LoopFlow_Config/loopflow_R2O")
    return root and octane.file.exists(root) and root or nil
end

local function load_pointer()
    local beside = scene_config_root()
    if beside then
        print("[R2O Camera] Project next to this scene: " .. beside)
        return { config_root = beside }
    end
    local path = pointer_path()
    local raw, err = read_file(path)
    if not raw then
        return nil, "No project pointer. Run R2O_Camera in Rhino first (saved .3dm). Missing: " .. path
    end
    local ok, data = pcall(decode_json, raw)
    if not ok or type(data) ~= "table" then
        return nil, "Project pointer is not valid JSON: " .. path
    end
    local root = data.config_root
    if type(root) ~= "string" or root:match("^%s*$") then
        return nil, "Project pointer config_root is empty."
    end
    print("[R2O Camera] Last project sent from Rhino: " .. root)
    return data
end

local function camera_json_candidates(pointer)
    local paths = {}
    if type(pointer.config_root_short) == "string" and pointer.config_root_short:match("%S") then
        paths[#paths + 1] = join_path(pointer.config_root_short, "live/camera.json")
    end
    paths[#paths + 1] = join_path(pointer.config_root, "live/camera.json")
    return paths
end

local function validate_camera(data)
    if type(data) ~= "table" then
        return "Camera JSON root must be an object"
    end
    if tonumber(data.schema_version) ~= 1 then
        return "Unsupported camera schema_version (need 1)"
    end
    for _, key in ipairs({ "position", "target", "up_vector" }) do
        local v = data[key]
        if type(v) ~= "table" or #v ~= 3 then
            return "Field " .. key .. " must be a numeric [x, y, z] array"
        end
        for i = 1, 3 do
            if type(v[i]) ~= "number" then
                return "Field " .. key .. " must be numeric"
            end
        end
    end
    if type(data.fov_degrees) ~= "number" then
        return "Field fov_degrees must be numeric"
    end
    return nil
end

-- ── 唯一 Render Target 接上的相機（在節點裡或已拉出都算）──────────────

local PIN_SPECS = {
    { name = "P_POSITION", key = "position", kind = "vec", label = "position" },
    { name = "P_TARGET", key = "target", kind = "vec", label = "target" },
    { name = "P_UP", key = "up_vector", kind = "vec", label = "up" },
    { name = "P_FOV", key = "fov_degrees", kind = "num", label = "fov" },
}

local function scene_graph()
    if not octane or not octane.project or not octane.project.getSceneGraph then
        return nil, "Octane scene API is not available."
    end
    local graph = octane.project.getSceneGraph()
    if not graph then
        return nil, "No scene graph."
    end
    return graph
end

local function find_render_targets(graph)
    local ok, rts = pcall(function()
        return graph:findNodes(octane.NT_RENDERTARGET, true)
    end)
    if (not ok) or type(rts) ~= "table" or #rts == 0 then
        local ok_plain, plain = pcall(function()
            return graph:findNodes(octane.NT_RENDERTARGET)
        end)
        if ok_plain and type(plain) == "table" then
            rts = plain
        end
    end
    if type(rts) ~= "table" then
        return {}
    end
    return rts
end

local function node_props(node)
    local ok, props = pcall(function()
        return node:getProperties()
    end)
    if ok and type(props) == "table" then
        return props
    end
    return nil
end

local function same_node(a, b)
    if a == b then
        return true
    end
    local pa, pb = node_props(a), node_props(b)
    if not pa or not pb then
        return false
    end
    return type(pa.name) == "string" and pa.name ~= "" and pa.name == pb.name and pa.type == pb.type
end

local function selected_render_target(rts)
    local ok, selected = pcall(function()
        return octane.project.getSelection()
    end)
    if not ok or type(selected) ~= "table" then
        return nil
    end
    local chosen
    for _, item in ipairs(selected) do
        for _, rt in ipairs(rts) do
            if same_node(item, rt) then
                if chosen and not same_node(chosen, rt) then
                    return nil, "several"
                end
                chosen = rt
            end
        end
    end
    return chosen
end

local function target_names(rts)
    local names = {}
    for _, rt in ipairs(rts) do
        names[#names + 1] = '"' .. tostring((node_props(rt) or {}).name) .. '"'
    end
    return table.concat(names, ", ")
end

local function named_render_target(rts)
    local found = {}
    for _, rt in ipairs(rts) do
        if (node_props(rt) or {}).name == TARGET_NAME then
            found[#found + 1] = rt
        end
    end
    if #found == 1 then
        return found[1]
    end
    return nil, (#found == 0 and "No" or "More than one") .. ' Render Target is named "' .. TARGET_NAME
        .. '". In this scene: ' .. target_names(rts)
end

local function choose_render_target()
    local graph, err = scene_graph()
    if not graph then
        return nil, err
    end
    local rts = find_render_targets(graph)
    if #rts == 0 then
        return nil, "No Render Target found."
    end
    if TARGET_NAME then
        return named_render_target(rts)
    end
    if #rts == 1 then
        return rts[1]
    end
    local chosen, sel_err = selected_render_target(rts)
    if sel_err == "several" then
        return nil, "Several Render Targets are selected. Select one, then run again."
    end
    if not chosen then
        return nil, "Found " .. #rts .. " Render Targets. Select one, then run again."
            .. (QUIET and " Or give one of these names: " .. target_names(rts) or "")
    end
    return chosen
end

local function type_label(node)
    local props = node_props(node) or {}
    local kind = "other"
    local node_type = props.type
    if node_type == octane.NT_CAM_THINLENS then
        kind = "Thin Lens"
    elseif octane.NT_CAM_UNIVERSAL ~= nil and node_type == octane.NT_CAM_UNIVERSAL then
        kind = "Universal"
    elseif octane.NT_CAM_PANORAMIC ~= nil and node_type == octane.NT_CAM_PANORAMIC then
        kind = "Panoramic"
    elseif octane.NT_CAM_BAKING ~= nil and node_type == octane.NT_CAM_BAKING then
        kind = "Baking"
    end
    if type(props.name) == "string" and props.name ~= "" then
        return kind .. ' "' .. props.name .. '"'
    end
    return kind
end

local function connected_camera(rt)
    local ok, cam = pcall(function()
        return rt:getConnectedNode(octane.P_CAMERA)
    end)
    if not ok or cam == nil then
        return nil, "The Render Target has no camera connected."
    end
    return cam
end

local function node_has_pin(node, pin_id)
    local ok_info, info = pcall(function()
        return node:getPinInfo(pin_id)
    end)
    if ok_info and info ~= nil then
        return true
    end
    local ok_count, count = pcall(function()
        return node:getPinCount()
    end)
    if ok_count and type(count) == "number" then
        for ix = 1, count do
            local ok_ix, ix_info = pcall(function()
                return node:getPinInfoIx(ix)
            end)
            if ok_ix and type(ix_info) == "table" and ix_info.id == pin_id then
                return true
            end
        end
        if ok_info then
            return false
        end
    end
    local ok_read = pcall(function()
        node:getPinValue(pin_id)
    end)
    return ok_read
end

local function close_num(a, b)
    return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= 0.001
end

local function vec_parts(value)
    if type(value) ~= "table" then
        return nil
    end
    if type(value[1]) == "number" then
        return value[1], value[2], value[3]
    end
    if type(value.x) == "number" then
        return value.x, value.y, value.z
    end
    return nil
end

local function values_match(kind, got, want)
    if kind == "num" then
        if type(got) == "table" then
            got = got[1]
        end
        return close_num(got, want)
    end
    local x, y, z = vec_parts(got)
    return close_num(x, want[1]) and close_num(y, want[2]) and close_num(z, want[3])
end

local function read_pin(node, pin_id)
    local ok, value = pcall(function()
        return node:getPinValue(pin_id)
    end)
    if not ok then
        return nil
    end
    return value
end

local function write_linked_value(node, pin_id, value)
    local ok, linked = pcall(function()
        return node:getConnectedNode(pin_id)
    end)
    if not ok or linked == nil then
        return false
    end
    local wrote = pcall(function()
        linked:setAttribute(octane.A_VALUE, value)
    end)
    return wrote
end

local function write_pin(node, pin_id, kind, value)
    pcall(function()
        node:setPinValue(pin_id, value)
    end)
    if values_match(kind, read_pin(node, pin_id), value) then
        return true
    end
    write_linked_value(node, pin_id, value)
    return values_match(kind, read_pin(node, pin_id), value)
end

local function apply_payload(data)
    local rt, err = choose_render_target()
    if not rt then
        return false, err
    end
    local cam, cam_err = connected_camera(rt)
    if not cam then
        return false, cam_err
    end
    local label = type_label(cam)
    local resolved = {}
    for _, spec in ipairs(PIN_SPECS) do
        local pin_id = octane[spec.name]
        if pin_id == nil or not node_has_pin(cam, pin_id) then
            return false, label .. " has no " .. spec.label .. " pin. Nodes were not changed."
        end
        resolved[#resolved + 1] = { spec = spec, pin_id = pin_id, value = data[spec.key] }
    end
    for _, item in ipairs(resolved) do
        if not write_pin(cam, item.pin_id, item.spec.kind, item.value) then
            return false, "Pin " .. item.spec.label .. " did not stick on " .. label .. "."
        end
    end
    return true, label
end

local function load_camera_payload()
    local pointer, err = load_pointer()
    if not pointer then
        return nil, err
    end
    local last_err
    for _, path in ipairs(camera_json_candidates(pointer)) do
        local raw, read_err = read_file(path)
        if raw then
            local ok, data = pcall(decode_json, raw)
            if not ok or type(data) ~= "table" then
                return nil, "camera.json is not valid JSON (partial write ignored)"
            end
            local verr = validate_camera(data)
            if verr then
                return nil, verr
            end
            return { data = data, text = raw, path = path }
        end
        last_err = read_err
    end
    return nil, "camera.json not found in " .. pointer.config_root .. ". Run ROCameraPush in Rhino first." .. (last_err and (" (" .. tostring(last_err) .. ")") or "")
end

local function apply_once()
    local loaded, err = load_camera_payload()
    if not loaded then
        message_box(err)
        return false
    end
    local ok, detail = apply_payload(loaded.data)
    if not ok then
        message_box(detail)
        return false
    end
    local revision = tonumber(loaded.data.revision)
    print(
        "[R2O Camera] Applied revision "
            .. tostring(revision or "?")
            .. " to "
            .. tostring(detail)
            .. ". Applied once. Run this script again (Ctrl+Q) to apply the latest camera."
    )
    return true
end

local done = apply_once()
if QUIET then
    return done and 0 or 1
end
