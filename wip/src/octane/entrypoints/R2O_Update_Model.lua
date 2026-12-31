-- R2O 2.0 Update Model：把等待中的新模型換進目前場景，不必關閉場景或 Octane。
-- 對象：場景裡每個 USDZ 節點；檔案旁有 `名稱_waiting.usdz` 才處理（ROModels 與 LoopFlow ToolBox 共用）。
-- 步驟：記下材質接線 → 清空檔名放開檔案 → 舊檔改名留在同一層 → 換上新檔 → 重新載入 → 核對接線。
-- 任何一步失敗就把舊檔換回來。不存場景。
-- 由 AI 執行時把 arg[1] 設成 "quiet"，只印結果、不開視窗。
-- Docs: wip/docs/工作流程.md
--
-- @description R2O Update Model
-- @shortcut Ctrl + U

-- AI 經 MCP 執行時只交出操作說明，不執行；人從選單或熱鍵執行不受影響。每支腳本同一段，測試會核對。
do
    local SCRIPT_FILE, OPENS_WINDOWS = "R2O_Update_Model.lua", false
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

local SCRIPT = "R2O Update Model"
local QUIET = type(arg) == "table" and arg[1] == "quiet"
local MB_ICONERROR = 0x00000010
local MB_ICONINFORMATION = 0x00000040

-- ── Windows 檔案（支援中文路徑；不覆蓋既有檔案）─────────────────────

local ffi
local function ensure_win()
    if ffi then
        return true
    end
    local ok, lib = pcall(require, "ffi")
    if not ok or not lib or lib.os ~= "Windows" then
        return false
    end
    -- 同一型別重複宣告沒有問題；分開包，避免一項失敗影響全部
    for _, decl in ipairs({
        "typedef void* HANDLE;",
        "typedef void* HWND;",
        "typedef unsigned long DWORD;",
        "typedef unsigned int UINT;",
        "typedef int BOOL;",
        "int MultiByteToWideChar(unsigned int, DWORD, const char*, int, wchar_t*, int);",
        "HANDLE CreateFileW(const wchar_t*, DWORD, DWORD, void*, DWORD, DWORD, HANDLE);",
        "BOOL ReadFile(HANDLE, void*, DWORD, DWORD*, void*);",
        "BOOL WriteFile(HANDLE, const void*, DWORD, DWORD*, void*);",
        "BOOL CloseHandle(HANDLE);",
        "DWORD GetFileSize(HANDLE, DWORD*);",
        "DWORD SetFilePointer(HANDLE, long, long*, DWORD);",
        "BOOL MoveFileExW(const wchar_t*, const wchar_t*, DWORD);",
        "DWORD GetLastError(void);",
        "int MessageBoxW(HWND, const wchar_t*, const wchar_t*, UINT);",
    }) do
        pcall(lib.cdef, decl)
    end
    ffi = lib
    return true
end

local function wide(text)
    local n = ffi.C.MultiByteToWideChar(65001, 0, text, #text, nil, 0)
    local buffer = ffi.new("wchar_t[?]", n + 1)
    ffi.C.MultiByteToWideChar(65001, 0, text, #text, buffer, n)
    buffer[n] = 0
    return buffer
end

local function report(text, is_error)
    print("[" .. SCRIPT .. "] " .. text)
    if QUIET or not ensure_win() then
        return
    end
    ffi.C.MessageBoxW(nil, wide(text), wide(SCRIPT), is_error and MB_ICONERROR or MB_ICONINFORMATION)
end

local function move_file(from, to)
    if ffi.C.MoveFileExW(wide(from), wide(to), 0) ~= 0 then
        return true
    end
    local code = tonumber(ffi.C.GetLastError())
    if code == 32 then
        return false, "the file is in use by another program"
    end
    return false, "Windows error " .. tostring(code)
end

local function open_handle(path, access, share, mode)
    local handle = ffi.C.CreateFileW(
        wide(path), ffi.cast("DWORD", access), share, nil, mode, 0x80, nil
    )
    if handle == nil or handle == ffi.cast("HANDLE", ffi.cast("intptr_t", -1)) then
        return nil
    end
    return handle
end

local function read_text(path)
    local handle = open_handle(path, 0x80000000, 7, 3)
    if not handle then
        return nil
    end
    local size = tonumber(ffi.C.GetFileSize(handle, nil))
    if size == 0 or size > 4000000 then
        ffi.C.CloseHandle(handle)
        return size == 0 and "" or nil
    end
    local buffer = ffi.new("uint8_t[?]", size)
    local count = ffi.new("DWORD[1]")
    local ok = ffi.C.ReadFile(handle, buffer, size, count, nil)
    ffi.C.CloseHandle(handle)
    if ok == 0 then
        return nil
    end
    return ffi.string(buffer, tonumber(count[0]))
end

-- USDZ 是 zip：檢查開頭與結尾標記。Octane 載入壞檔不會回報錯誤，所以要先擋下。
local function is_complete(path)
    if path:sub(-5):lower() ~= ".usdz" then
        return true
    end
    local handle = open_handle(path, 0x80000000, 7, 3)
    if not handle then
        return false
    end
    local function bytes(from, origin)
        local buffer = ffi.new("uint8_t[?]", 4)
        local count = ffi.new("DWORD[1]")
        ffi.C.SetFilePointer(handle, from, nil, origin)
        ffi.C.ReadFile(handle, buffer, 4, count, nil)
        return ffi.string(buffer, tonumber(count[0]))
    end
    local ok = bytes(0, 0) == "PK\3\4" and bytes(-22, 2) == "PK\5\6"
    ffi.C.CloseHandle(handle)
    return ok
end

local function write_text(path, text)
    local handle = open_handle(path, 0x40000000, 0, 2)
    if not handle then
        return false
    end
    local count = ffi.new("DWORD[1]")
    local ok = ffi.C.WriteFile(handle, text, #text, count, nil)
    ffi.C.CloseHandle(handle)
    return ok ~= 0 and tonumber(count[0]) == #text
end

-- ── 檔名與匯出時間（規則同 foundation/model_history.py）──────────────

local function file_name(path)
    return path:match("([^\\]+)$") or path
end

local function modified_stamp(path)
    return os.date("%y%m%d_%H%M%S", math.floor(octane.file.getModifiedTime(path) / 1000))
end

-- 只有 ROModels 的 models/R2O.usdz 有對照檔；其他來源不建立。
local function history_log(path)
    local root = path:match("^(.*)\\[Mm][Oo][Dd][Ee][Ll][Ss]\\[Rr]2[Oo]%.[Uu][Ss][Dd][Zz]$")
    return root and (root .. "\\r2o_models.log") or nil
end

local function read_rows(log)
    local rows = {}
    for line in ((log and read_text(log)) or ""):gmatch("[^\r\n]+") do
        local stamp, name = line:match("^%s*(%S+)%s+(.-)%s*$")
        if stamp and stamp:sub(1, 1) ~= "#" and name ~= "" then
            rows[#rows + 1] = { stamp, name }
        end
    end
    return rows
end

local function current_row(rows, name)
    for i = #rows, 1, -1 do
        if rows[i][2] == name then
            return rows[i]
        end
    end
end

local function free_backup(stem, ext, stamp)
    local path = stem .. "_" .. stamp .. ext
    local n = 2
    while octane.file.exists(path) do
        path = stem .. "_" .. stamp .. "_" .. n .. ext
        n = n + 1
    end
    return path
end

-- ── 場景裡的 USDZ 節點 ───────────────────────────────────────────────

local function find_models(graph, found)
    for _, item in ipairs(graph:getOwnedItems()) do
        local props = item:getProperties()
        if props.isGraph then
            if props.type == octane.GT_GEOMETRYARCHIVE then
                found[#found + 1] = item
            else
                find_models(item, found)
            end
        end
    end
    return found
end

local function material_pins(item)
    local pins, count = {}, 0
    for _, linker in ipairs(item:getInputNodes()) do
        local props = linker:getProperties()
        if props.type == octane.NT_IN_MATERIAL then
            local node = linker:getConnectedNode(octane.P_INPUT)
            local node_props = node and node:getProperties()
            pins[props.name] = {
                -- 內嵌材質屬於模型本身；只有接在外面的材質需要核對
                outside = node_props and node_props.pinOwned ~= true and node_props.name or nil,
            }
            count = count + 1
        end
    end
    return pins, count
end

local function short_pin(name)
    return (name:match("([^/]+)$") or name):gsub("^material_", "")
end

local function waiting_models()
    local by_file, ready = {}, {}
    local total = 0
    for _, item in ipairs(find_models(octane.project.getSceneGraph(), {})) do
        local file = tostring(item:getAttribute(octane.A_FILENAME) or ""):gsub("/", "\\")
        local stem, ext = file:match("^(.*)(%.[^.\\]+)$")
        if stem then
            total = total + 1
            local key = file:lower()
            local entry = by_file[key]
            if not entry then
                entry = { file = file, stem = stem, ext = ext, waiting = stem .. "_waiting" .. ext, uses = {} }
                by_file[key] = entry
                if octane.file.exists(entry.waiting) then
                    ready[#ready + 1] = entry
                end
            end
            entry.uses[#entry.uses + 1] = item
        end
    end
    return ready, total
end

-- ── 換檔 ─────────────────────────────────────────────────────────────

local function set_file(entry, file)
    for _, use in ipairs(entry.uses) do
        use:setAttribute(octane.A_FILENAME, file, true)
    end
end

-- 回傳：成功與否、訊息
local function swap(entry)
    local name = file_name(entry.file)
    local log = history_log(entry.file)
    local rows = read_rows(log)
    local row = current_row(rows, name)
    local has_old = octane.file.exists(entry.file)
    local new_stamp = modified_stamp(entry.waiting)
    local old_stamp = has_old and ((row and row[1]) or modified_stamp(entry.file))

    if has_old and octane.file.getModifiedTime(entry.waiting) < octane.file.getModifiedTime(entry.file) then
        return false, name .. ": the waiting model is older than the current one, so nothing was changed."
    end

    if not is_complete(entry.waiting) then
        return false, name .. ": the new model file is damaged or unreadable, so nothing was changed. Export it again."
    end

    local before = {}
    for i, use in ipairs(entry.uses) do
        before[i] = material_pins(use)
    end

    set_file(entry, "")
    local kept
    if has_old then
        kept = free_backup(entry.stem, entry.ext, old_stamp)
        local ok, err = move_file(entry.file, kept)
        if not ok then
            set_file(entry, entry.file)
            return false, name .. ": could not keep the old model (" .. err .. "). The old model is still in the scene."
        end
    end
    local ok, err = move_file(entry.waiting, entry.file)
    if not ok then
        if kept then
            move_file(kept, entry.file)
        end
        set_file(entry, entry.file)
        return false, name .. ": could not switch to the new model (" .. err .. "). The old model is still in the scene."
    end
    set_file(entry, entry.file)

    local lines = { name .. ": updated." }
    if kept then
        lines[#lines + 1] = "Old model kept as " .. file_name(kept) .. "."
    end
    if log then
        if kept then
            if row then
                row[2] = file_name(kept)
            else
                rows[#rows + 1] = { old_stamp, file_name(kept) }
            end
        end
        rows[#rows + 1] = { new_stamp, name }
        local text = {}
        for _, r in ipairs(rows) do
            text[#text + 1] = r[1] .. "  " .. r[2] .. "\n"
        end
        if not write_text(log, table.concat(text)) then
            lines[#lines + 1] = "Could not update r2o_models.log."
        end
    end

    -- 同一個檔被多個節點使用時，同樣的訊息只留一次
    local seen = {}
    local function note(text)
        if not seen[text] then
            seen[text] = true
            lines[#lines + 1] = text
        end
    end
    for i, use in ipairs(entry.uses) do
        local after = material_pins(use)
        local names = {}
        for pin in pairs(before[i]) do
            names[#names + 1] = pin
        end
        for pin in pairs(after) do
            if not before[i][pin] then
                names[#names + 1] = pin
            end
        end
        table.sort(names)
        for _, pin in ipairs(names) do
            local old, now = before[i][pin], after[pin]
            if not old then
                note("New material input: " .. short_pin(pin))
            elseif not now then
                note("Material input is gone: " .. short_pin(pin)
                    .. (old.outside and (" (was connected to " .. old.outside .. ")") or ""))
            elseif old.outside and now.outside ~= old.outside then
                note("Reconnect this material: " .. short_pin(pin) .. " (was connected to " .. old.outside .. ")")
            end
        end
    end
    return true, table.concat(lines, "\n")
end

local function main()
    if not ensure_win() then
        report("This script needs Windows.", true)
        return 1
    end
    local ready, total = waiting_models()
    if #ready == 0 then
        report(total == 0
            and "No USDZ model in this scene. Load R2O.usdz first."
            or "No new model is waiting. The scene already uses the latest export.", false)
        return 0
    end

    local messages, failed, updated = {}, false, false
    for _, entry in ipairs(ready) do
        local ok, text
        -- OctaneRender 2027.1 從含中文的路徑載入 USDZ 會讓腳本直接中斷（2026.6 正常），
        -- pcall 也接不住，會留下空模型，所以先擋下。
        if entry.file:find("[\128-\255]") then
            ok, text = false, file_name(entry.file) .. ": not updated. OctaneRender 2027.1 cannot load a USDZ from a path"
                .. " with Chinese or other non-English characters. The scene was not changed."
                .. " Move the project to a folder with an English path.\n" .. entry.file
        else
            ok, text = swap(entry)
        end
        failed = failed or not ok
        updated = updated or ok
        messages[#messages + 1] = text
    end
    if updated then
        messages[#messages + 1] = "Save the scene to keep the updated model."
    end
    report(table.concat(messages, "\n\n"), failed)
    return failed and 1 or 0
end

return main()
