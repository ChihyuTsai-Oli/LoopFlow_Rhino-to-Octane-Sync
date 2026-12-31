-- Pattern Probe：測試腳本，不是正式指令。
-- 方案 B：節點固定叫 PatternProbe，不選貼圖資料夾。
-- 先在節點圖選取一顆 Auto PBR 材料，再執行。沒有選取就停止並跳出視窗，不自動挑場景裡的材料。
-- 這份模型以公分計。畫面上的數字直接是場景單位，60 就是 60 公分。
-- 法線分量絕對值最大的軸當投影面；同分時先 Y、再 Z、最後 X。轉角會換軸，不假設無縫。
-- 負法線會翻轉一個軸，讓對向面的方向不要鏡射。法線缺失時用地面（XZ）。
-- 接縫寬度是完整縫寬，左右各一半。Texture scale 只影響投影，不改變板材節距。
-- 接上的材料節點裡，albedo、roughness、normal 改用這顆投影。不改 Auto PBR 腳本。
-- PatternProbe_Outputs 用來看 2027.1 是否仍只允許一個輸出。成功只寫 log。
--
-- @description Pattern Probe

-- AI 經 MCP 執行時只交出操作說明，不執行；人從選單或熱鍵執行不受影響。每支腳本同一段，測試會核對。
do
    local SCRIPT_FILE, OPENS_WINDOWS = "PatternProbe.lua", true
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

local SCRIPT = "Pattern Probe"

local MATH = [=[
int imod(int a, int b)
{
    int m = a % b;
    if (m < 0)
        m += b;
    return m;
}

void pattern_st(point p, normal n, output float s, output float t)
{
    float ax = abs(n[0]);
    float ay = abs(n[1]);
    float az = abs(n[2]);
    if (ay >= ax && ay >= az)
    {
        s = p[0];
        t = p[2];
        if (n[1] < 0)
            t = -t;
    }
    else if (az >= ax && az >= ay)
    {
        s = p[0];
        t = p[1];
        if (n[2] < 0)
            s = -s;
    }
    else
    {
        s = p[2];
        t = p[1];
        if (n[0] < 0)
            s = -s;
    }
}

void pattern_cell(
    float s, float t,
    float widthM, float heightM, int mode,
    output int col, output int row,
    output float lu, output float lv)
{
    float s2 = s;
    int row0 = (int)floor(t / heightM);
    if (mode == 1)
        s2 += 0.5 * widthM * (float)imod(row0, 2);
    else if (mode == 2)
        s2 += widthM * (float)imod(row0, 3) / 3.0;
    else if (mode == 3)
        s2 += 0.25 * widthM * (float)imod(row0, 4);
    col = (int)floor(s2 / widthM);
    row = row0;
    lu = s2 - (float)col * widthM;
    lv = t - (float)row * heightM;
}
]=]

local PROJECTION_CODE = MATH .. [=[

shader PatternProjection(
    int isImageProjection = 0 [[ int builtin = 1 ]],
    float space = 0 [[ string label = "Space", float min = 0, float max = 1 ]],
    float widthCm = 60 [[ string label = "Width cm", float min = 0.01, float max = 300 ]],
    float heightCm = 30 [[ string label = "Height cm", float min = 0.01, float max = 300 ]],
    float textureCm = 100 [[ string label = "Texture scale", float min = 0.01, float max = 300 ]],
    int mode = 0 [[ string label = "Pattern", int min = 0, int max = 3 ]],
    int textureMode = 1 [[ string label = "Texture", int min = 0, int max = 1 ]],
    float seed = 1 [[ string label = "Seed", float min = 0, float max = 10000 ]],
    float groupCount = 2 [[ string label = "Texture groups", float min = 2, float max = 3 ]],
    float size1 = 1 [[ string label = "Group 1 size", float min = 0.01, float max = 10 ]],
    float shift1 = 0 [[ string label = "Group 1 shift cm", float min = -300, float max = 300 ]],
    float rot1 = 0 [[ string label = "Group 1 rotate", float min = -180, float max = 180 ]],
    float size2 = 0.65 [[ string label = "Group 2 size", float min = 0.01, float max = 10 ]],
    float shift2 = 30 [[ string label = "Group 2 shift cm", float min = -300, float max = 300 ]],
    float rot2 = 90 [[ string label = "Group 2 rotate", float min = -180, float max = 180 ]],
    float size3 = 1.4 [[ string label = "Group 3 size", float min = 0.01, float max = 10 ]],
    float shift3 = 0 [[ string label = "Group 3 shift cm", float min = -300, float max = 300 ]],
    float rot3 = -45 [[ string label = "Group 3 rotate", float min = -180, float max = 180 ]],
    output point uvw = 0)
{
    float widthM = max(widthCm, 0.01);
    float heightM = max(heightCm, 0.01);
    float textureM = max(textureCm, 0.01);
    int spaceI = (int)floor(space + 0.5);
    int modeI = clamp(mode, 0, 3);
    point p = P;
    normal n = N;
    if (spaceI == 0)
    {
        p = transform("object", P);
        n = transform("object", N);
    }
    else
    {
        p = transform("world", P);
        n = transform("world", N);
    }
    float s = 0;
    float t = 0;
    pattern_st(p, n, s, t);
    int col = 0;
    int row = 0;
    float lu = 0;
    float lv = 0;
    pattern_cell(s, t, widthM, heightM, modeI, col, row, lu, lv);
    int groups = clamp((int)floor(groupCount + 0.5), 2, 3);
    float pick = noise("cell", point((float)col, (float)row, seed + 29));
    int group = (int)floor(pick * (float)groups);
    if (group < 0)
        group = 0;
    if (group >= groups)
        group = groups - 1;
    float gSize = size1;
    float gShift = shift1;
    float gRot = rot1;
    if (group == 1)
    {
        gSize = size2;
        gShift = shift2;
        gRot = rot2;
    }
    else if (group == 2)
    {
        gSize = size3;
        gShift = shift3;
        gRot = rot3;
    }
    gSize = max(gSize, 0.01);
    float tu = (s + gShift) / (textureM * gSize);
    float tv = t / (textureM * gSize);
    int texMode = textureMode;
    if (texMode != 0)
    {
        float ox = noise("cell", point((float)col, (float)row, seed + 3));
        float oy = noise("cell", point((float)col, (float)row, seed + 11));
        tu += (ox - 0.5) * 8;
        tv += (oy - 0.5) * 8;
    }
    float ang = radians(gRot);
    float ct = cos(ang);
    float st = sin(ang);
    float ru = ct * tu - st * tv;
    float rv = st * tu + ct * tv;
    tu = ru;
    tv = rv;
    tu += (float)isImageProjection * 0 + lu * 0 + lv * 0;
    uvw = point(tu, tv, 0);
}
]=]

local MASK_CODE = MATH .. [=[

shader PatternMask(
    float space = 0 [[ string label = "Space", float min = 0, float max = 1 ]],
    float widthCm = 60 [[ string label = "Width cm", float min = 0.01, float max = 300 ]],
    float heightCm = 30 [[ string label = "Height cm", float min = 0.01, float max = 300 ]],
    float jointCm = 0.3 [[ string label = "Joint cm", float min = 0, float max = 2 ]],
    int mode = 0 [[ string label = "Pattern", int min = 0, int max = 3 ]],
    output color c = 0)
{
    float widthM = max(widthCm, 0.01);
    float heightM = max(heightCm, 0.01);
    float jointM = max(jointCm, 0);
    int spaceI = (int)floor(space + 0.5);
    int modeI = clamp(mode, 0, 3);
    point p = P;
    normal n = N;
    if (spaceI == 0)
    {
        p = transform("object", P);
        n = transform("object", N);
    }
    else
    {
        p = transform("world", P);
        n = transform("world", N);
    }
    float s = 0;
    float t = 0;
    pattern_st(p, n, s, t);
    int col = 0;
    int row = 0;
    float lu = 0;
    float lv = 0;
    pattern_cell(s, t, widthM, heightM, modeI, col, row, lu, lv);
    float edge = min(min(lu, widthM - lu), min(lv, heightM - lv));
    if (jointM > 0 && edge < jointM * 0.5)
        c = 0;
    else
        c = 1;
}

]=]

local HEIGHT_CODE = MATH .. [=[

shader PatternHeight(
    float space = 0 [[ string label = "Space", float min = 0, float max = 1 ]],
    float widthCm = 60 [[ string label = "Width cm", float min = 0.01, float max = 300 ]],
    float heightCm = 30 [[ string label = "Height cm", float min = 0.01, float max = 300 ]],
    float jointCm = 0.3 [[ string label = "Joint cm", float min = 0, float max = 2 ]],
    float depthCm = 1 [[ string label = "Depth cm", float min = 0, float max = 1 ]],
    float bevelCm = 0.2 [[ string label = "Bevel cm", float min = 0, float max = 1 ]],
    int mode = 0 [[ string label = "Pattern", int min = 0, int max = 3 ]],
    output color c = 1)
{
    float widthM = max(widthCm, 0.01);
    float heightM = max(heightCm, 0.01);
    float jointM = max(jointCm, 0);
    float depth = clamp(depthCm, 0, 1);
    int spaceI = (int)floor(space + 0.5);
    int modeI = clamp(mode, 0, 3);
    point p = P;
    normal n = N;
    if (spaceI == 0)
    {
        p = transform("object", P);
        n = transform("object", N);
    }
    else
    {
        p = transform("world", P);
        n = transform("world", N);
    }
    float s = 0;
    float t = 0;
    pattern_st(p, n, s, t);
    int col = 0;
    int row = 0;
    float lu = 0;
    float lv = 0;
    pattern_cell(s, t, widthM, heightM, modeI, col, row, lu, lv);
    float edge = min(min(lu, widthM - lu), min(lv, heightM - lv));
    float h = 1;
    if (depth > 0 && jointM > 0)
    {
        float floorH = 1 - depth;
        float jointHalf = jointM * 0.5;
        float bevel = max(bevelCm, 0);
        if (bevel <= 0)
        {
            if (edge < jointHalf)
                h = floorH;
        }
        else
        {
            float u = smoothstep(jointHalf, jointHalf + bevel, edge);
            h = mix(floorH, 1, u);
        }
    }
    c = color(h);
}

]=]

local VARIATION_CODE = MATH .. [=[

shader PatternVariation(
    float space = 0 [[ string label = "Space", float min = 0, float max = 1 ]],
    float widthCm = 60 [[ string label = "Width cm", float min = 0.01, float max = 300 ]],
    float heightCm = 30 [[ string label = "Height cm", float min = 0.01, float max = 300 ]],
    int mode = 0 [[ string label = "Pattern", int min = 0, int max = 3 ]],
    float brightness = 0.5 [[ string label = "Brightness", float min = 0, float max = 1 ]],
    float seed = 1 [[ string label = "Seed", float min = 0, float max = 10000 ]],
    output color c = 1)
{
    float widthM = max(widthCm, 0.01);
    float heightM = max(heightCm, 0.01);
    int spaceI = (int)floor(space + 0.5);
    int modeI = clamp(mode, 0, 3);
    point p = P;
    normal n = N;
    if (spaceI == 0)
    {
        p = transform("object", P);
        n = transform("object", N);
    }
    else
    {
        p = transform("world", P);
        n = transform("world", N);
    }
    float s = 0;
    float t = 0;
    pattern_st(p, n, s, t);
    int col = 0;
    int row = 0;
    float lu = 0;
    float lv = 0;
    pattern_cell(s, t, widthM, heightM, modeI, col, row, lu, lv);
    float h = noise("cell", point((float)col, (float)row, seed + 17));
    float shade = 1 + (h * 2 - 1) * brightness;
    c = color(clamp(shade, 0, 1));
    lu = 0;
    lv = 0;
}
]=]

local UV_CODE = [=[
shader PatternUV(
    point projection = P [[ string label = "Projection", string inputType = "projection" ]],
    output color c = 0)
{
    c = color(projection[0] - floor(projection[0]), projection[1] - floor(projection[1]), 0);
}
]=]

local UV_IMAGE_CODE = [=[
shader PatternUVImage(
    point projection = P [[ string label = "Projection", string inputType = "projection", string variant = "image" ]],
    output color c = 0)
{
    c = color(projection[0] - floor(projection[0]), projection[1] - floor(projection[1]), 0);
}
]=]

local OUTPUTS_CODE = [=[
shader PatternOutputs(
    output color c = 0,
    output float mask = 0)
{
    c = color(1, 0, 0);
    mask = 1;
}
]=]

local _win_ready = false
local function message_box(text)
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
    local w_text = to_wide(tostring(text or ""))
    local w_caption = to_wide(SCRIPT)
    if w_text and w_caption then
        pcall(function()
            ffi.C.MessageBoxW(nil, w_text, w_caption, 0x00000010)
        end)
    end
end

local close_undo = nil
local function fail(text)
    if close_undo then
        local closer = close_undo
        close_undo = nil
        closer()
    end
    message_box(text)
end

local CHOOSE_MATERIAL = "Select one Auto PBR material node, then run Pattern Probe again."

local function popup(text)
    print("[" .. SCRIPT .. "] " .. tostring(text))
    local shown = false
    if octane.gui and octane.gui.showDialog and octane.gui.dialogType and octane.gui.dialogType.ERROR_DIALOG then
        local ok_dialog = pcall(function()
            octane.gui.showDialog{
                type = octane.gui.dialogType.ERROR_DIALOG,
                title = SCRIPT,
                text = tostring(text),
            }
        end)
        shown = ok_dialog
    end
    if not shown then
        message_box(text)
    end
end

local function selection_name(item)
    if not item or not item.getProperties then
        return "unnamed"
    end
    local ok_props, props = pcall(function()
        return item:getProperties()
    end)
    if ok_props and type(props) == "table" and type(props.name) == "string" and props.name ~= "" then
        return props.name
    end
    return "unnamed"
end

local function owns_universal(graph)
    if not graph or not graph.getOwnedItems or not octane.NT_MAT_UNIVERSAL then
        return false
    end
    local ok_items, items = pcall(function()
        return graph:getOwnedItems()
    end)
    if not ok_items or type(items) ~= "table" then
        return false
    end
    for _, item in ipairs(items) do
        local ok_props, props = pcall(function()
            return item:getProperties()
        end)
        if ok_props and type(props) == "table" and props.type == octane.NT_MAT_UNIVERSAL then
            return true
        end
    end
    return false
end

local function material_graph_of(item)
    if owns_universal(item) then
        return item
    end
    if not item or not item.getProperties then
        return nil
    end
    local ok_props, props = pcall(function()
        return item:getProperties()
    end)
    local owner = ok_props and type(props) == "table" and props.graphOwner or nil
    if owner and owner ~= item and owns_universal(owner) then
        return owner
    end
    return nil
end

local function is_probe_name(name)
    if type(name) ~= "string" then
        return false
    end
    if name == "PatternProbe" then
        return true
    end
    return name:match("^PatternProbe %d+$") ~= nil
end

local function pattern_probe_of(item)
    if not item or not item.getProperties then
        return nil
    end
    if is_probe_name(selection_name(item)) then
        return item
    end
    local ok_props, props = pcall(function()
        return item:getProperties()
    end)
    local owner = ok_props and type(props) == "table" and props.graphOwner or nil
    if owner and owner ~= item and is_probe_name(selection_name(owner)) then
        return owner
    end
    return nil
end

local function append_unique(list, item)
    if not item then
        return
    end
    for _, existing in ipairs(list) do
        if existing == item then
            return
        end
    end
    list[#list + 1] = item
end

local function chosen_targets()
    local ok_sel, sel = pcall(function()
        return octane.project.getSelection()
    end)
    if not ok_sel or type(sel) ~= "table" or #sel == 0 then
        popup(CHOOSE_MATERIAL)
        return nil, nil, nil
    end
    local graphs = {}
    local probes = {}
    for _, item in ipairs(sel) do
        local probe_item = pattern_probe_of(item)
        if probe_item then
            append_unique(probes, probe_item)
        else
            local graph = material_graph_of(item)
            if graph and not is_probe_name(selection_name(graph)) then
                append_unique(graphs, graph)
            end
        end
    end
    if #probes > 1 then
        local names = {}
        for _, probe_item in ipairs(probes) do
            names[#names + 1] = selection_name(probe_item)
        end
        popup("Select only one PatternProbe.\nSelected: " .. table.concat(names, ", "))
        return nil, nil, nil
    end
    if #graphs == 1 then
        return graphs[1], "selected " .. selection_name(graphs[1]), probes[1]
    end
    if #graphs > 1 then
        local names = {}
        for _, graph in ipairs(graphs) do
            names[#names + 1] = selection_name(graph)
        end
        popup("Select only one Auto PBR material node.\nSelected: " .. table.concat(names, ", "))
        return nil, nil, nil
    end
    popup(CHOOSE_MATERIAL)
    return nil, nil, nil
end

local chosen_host, chosen_note, chosen_probe = chosen_targets()
if not chosen_host then
    return
end

local function first_named(graph, name)
    if not graph or not graph.findItemsByName then
        return nil
    end
    local ok, items = pcall(function()
        return graph:findItemsByName(name)
    end)
    if not ok or type(items) ~= "table" then
        return nil
    end
    return items[1]
end

local function current_graph()
    local ok, graph = pcall(function()
        return octane.project.getCurrentGraph()
    end)
    if ok and graph then
        return graph
    end
    ok, graph = pcall(function()
        return octane.project.getSceneGraph()
    end)
    if ok and graph then
        return graph
    end
    return nil
end

local function compile_osl(node, code)
    local ok_set, err_set = pcall(function()
        node:setAttribute(octane.A_SHADER_CODE, code, false)
    end)
    if not ok_set then
        ok_set, err_set = pcall(function()
            node:setAttribute(octane.A_SHADER_CODE, code)
        end)
    end
    if not ok_set then
        return false, tostring(err_set)
    end
    local ok_eval, err_eval = pcall(function()
        node:evaluate()
    end)
    if not ok_eval then
        return false, tostring(err_eval)
    end
    return true, nil
end

local function pin_report(node)
    local ok, count = pcall(function()
        return node:getPinCount()
    end)
    if not ok or type(count) ~= "number" then
        return 0, "pins unavailable"
    end
    local outputs = 0
    local parts = {}
    for ix = 1, count do
        local ok_info, info = pcall(function()
            return node:getPinInfoIx(ix)
        end)
        if ok_info and type(info) == "table" then
            local name = info.name
            if type(name) ~= "string" or name == "" then
                name = tostring(info.id or ix)
            end
            local kind = "in"
            if info.isOutput == true or info.isOut == true then
                kind = "out"
                outputs = outputs + 1
            end
            parts[#parts + 1] = kind .. " " .. name
        end
    end
    if #parts == 0 then
        return outputs, "no pins"
    end
    return outputs, table.concat(parts, ", ")
end

local function ensure_node(graph, name, nodeType, x, y)
    local node = first_named(graph, name)
    if node then
        return node, false
    end
    local ok, created = pcall(function()
        return octane.node.create{
            type = nodeType,
            name = name,
            graphOwner = graph,
            position = { x, y },
        }
    end)
    if not ok or not created then
        return nil, tostring(created)
    end
    return created, true
end

local function set_value(node, value)
    pcall(function()
        node:setAttribute(octane.A_VALUE, value, false)
    end)
    pcall(function()
        node:evaluate()
    end)
end

local function connect_pin(node, pinName, source)
    return pcall(function()
        node:connectTo(pinName, source)
    end)
end

if not octane.NT_TEX_OSL or not octane.NT_PROJ_OSL or not octane.A_SHADER_CODE then
    fail("This Octane build has no OSL shader code attribute.")
    return
end

local parent = current_graph()
if not parent then
    fail("No current node graph.")
    return
end

local function find_named_owned(graph, name)
    local by_name = first_named(graph, name)
    if by_name then
        return by_name, "found by name"
    end
    if not graph or not graph.getOwnedItems then
        return nil, "current graph has no items"
    end
    local ok_items, items = pcall(function()
        return graph:getOwnedItems()
    end)
    if not ok_items or type(items) ~= "table" then
        return nil, "could not list the current graph"
    end
    local names = {}
    for _, item in pairs(items) do
        if type(item) == "userdata" or type(item) == "table" then
            local item_name = selection_name(item)
            names[#names + 1] = item_name
            if item_name == name then
                return item, "found among " .. tostring(#names) .. " items"
            end
        end
    end
    if #names == 0 then
        return nil, "current graph is empty"
    end
    return nil, "not in current graph: " .. table.concat(names, ", ")
end

local function owner_graph(item, fallback)
    if item and item.getProperties then
        local ok_props, props = pcall(function()
            return item:getProperties()
        end)
        local owner = ok_props and type(props) == "table" and props.graphOwner or nil
        if owner and owner ~= item then
            return owner
        end
    end
    return fallback
end

local function item_position(item)
    if not item or not item.getProperties then
        return { 0, 0 }
    end
    local ok_props, props = pcall(function()
        return item:getProperties()
    end)
    if ok_props and type(props) == "table" and type(props.position) == "table" then
        return { props.position[1] or 0, props.position[2] or 0 }
    end
    return { 0, 0 }
end

local function unique_name(graph, base)
    if not find_named_owned(graph, base) then
        return base
    end
    local index = 2
    while find_named_owned(graph, base .. " " .. tostring(index)) and index < 100 do
        index = index + 1
    end
    return base .. " " .. tostring(index)
end

local function begin_undo()
    local pairs_to_try = {
        { "beginUndo", "endUndo" },
        { "startUndo", "endUndo" },
        { "beginUndoBlock", "endUndoBlock" },
        { "startUndoBlock", "endUndoBlock" },
        { "openUndo", "closeUndo" },
        { "pushUndo", "popUndo" },
    }
    local function field(home, name)
        if home == nil then
            return nil
        end
        local ok, value = pcall(function()
            return home[name]
        end)
        if ok then
            return value
        end
        return nil
    end
    local homes = { octane.project, octane.undo, octane.commands, octane }
    for _, home in ipairs(homes) do
        for _, pair in ipairs(pairs_to_try) do
            local starter = field(home, pair[1])
            local ender = field(home, pair[2])
            if type(starter) == "function" and type(ender) == "function" then
                local opened = pcall(function()
                    starter("Pattern Probe")
                end)
                if not opened then
                    opened = pcall(function()
                        starter()
                    end)
                end
                if opened then
                    close_undo = function()
                        pcall(function()
                            ender()
                        end)
                    end
                    return "undo group opened"
                end
            end
        end
    end
    return "undo was not available"
end

local function pattern_base_name(name)
    local base = name
    while true do
        local stripped = base:gsub(" Pattern$", "")
        stripped = stripped:gsub("_PT_%d+$", "")
        if stripped == base or stripped == "" then
            return base
        end
        base = stripped
    end
end

local function next_pt_name(graph, name)
    local base = pattern_base_name(name)
    local index = 1
    while index < 100 do
        local candidate = string.format("%s_PT_%02d", base, index)
        if not find_named_owned(graph, candidate) then
            return candidate
        end
        index = index + 1
    end
    return string.format("%s_PT_%02d", base, index)
end

local function has_pattern_input(graph)
    local labels = { "Pattern projection", "Pattern mask", "Pattern shade", "Pattern height" }
    for _, label in ipairs(labels) do
        if find_named_owned(graph, label) then
            return true
        end
    end
    return false
end

parent = owner_graph(chosen_host, parent)
local undo_note = begin_undo()
local source_material = chosen_host
local source_name = selection_name(source_material)
local source_pos = item_position(source_material)
local should_copy = not has_pattern_input(source_material)
local copy_name = should_copy and next_pt_name(parent, source_name) or nil

local function take_copy(candidate, err_text)
    if not candidate or candidate == source_material then
        return nil, err_text or "copy returned the original material"
    end
    if not owns_universal(candidate) then
        local as_graph = material_graph_of(candidate)
        if as_graph and as_graph ~= source_material and owns_universal(as_graph) then
            candidate = as_graph
        end
    end
    if not candidate or candidate == source_material or not owns_universal(candidate) then
        return nil, err_text or "copy is not a material"
    end
    return candidate, nil
end

local material_copy = nil
local copy_err = nil
if should_copy then
    local ok_tree, tree_result = pcall(function()
        return parent:copyItemTree(source_material)
    end)
    if ok_tree then
        material_copy, copy_err = take_copy(tree_result, "copyItemTree did not return a material")
    else
        copy_err = tostring(tree_result)
    end
    if not material_copy and octane.nodegraph and octane.nodegraph.createRootGraph then
        local ok_root, temp_graph = pcall(function()
            return octane.nodegraph.createRootGraph("PatternProbe Copy")
        end)
        if ok_root and temp_graph and temp_graph.copyItemTree and parent.copyFrom and temp_graph.getOwnedItems then
            local ok_into, into_result = pcall(function()
                return temp_graph:copyItemTree(source_material)
            end)
            if ok_into and into_result then
                local ok_from, copies = pcall(function()
                    return parent:copyFrom(temp_graph:getOwnedItems())
                end)
                if ok_from and type(copies) == "table" then
                    for _, item in pairs(copies) do
                        local accepted = take_copy(item, nil)
                        if accepted then
                            material_copy = accepted
                            copy_err = nil
                            break
                        end
                    end
                    if not material_copy then
                        copy_err = "copied items were not a material"
                    end
                else
                    copy_err = tostring(copies)
                end
            else
                copy_err = tostring(into_result)
            end
        end
    end
    if not material_copy then
        fail("Could not copy the selected material. The original was left unchanged. " .. tostring(copy_err))
        return
    end
    pcall(function()
        material_copy:updateProperties({
            name = copy_name,
            position = { (source_pos[1] or 0) + 360, source_pos[2] or 0 },
        })
    end)
    if selection_name(material_copy) ~= copy_name then
        pcall(function()
            material_copy.name = copy_name
        end)
    end
    chosen_host = material_copy
    chosen_note = "copied " .. source_name .. " to " .. selection_name(material_copy)
    if selection_name(material_copy) == source_name then
        chosen_note = chosen_note .. ", rename failed"
    end
else
    chosen_note = "using " .. source_name .. " with existing inputs"
end

local graph_name = chosen_probe and selection_name(chosen_probe) or unique_name(parent, "PatternProbe")
local probe = chosen_probe
local probe_found_note = chosen_probe and ("using selected " .. graph_name) or ("new " .. graph_name)
local saved_values = {}
local probe_replaced = false
local probe_destroy_note = chosen_probe and "kept selected PatternProbe" or nil
local PIN_VALUE_NAMES = {
    mode = "Pattern",
    widthCm = "Width cm",
    heightCm = "Height cm",
    jointCm = "Joint cm",
    depthCm = "Depth cm",
    bevelCm = "Bevel cm",
    textureMode = "Texture",
    textureCm = "Texture scale",
    brightness = "Brightness",
    seed = "Seed",
    groupCount = "Texture groups",
    size1 = "Group 1 size",
    shift1 = "Group 1 shift cm",
    rot1 = "Group 1 rotate",
    size2 = "Group 2 size",
    shift2 = "Group 2 shift cm",
    rot2 = "Group 2 rotate",
    size3 = "Group 3 size",
    shift3 = "Group 3 shift cm",
    rot3 = "Group 3 rotate",
}
local function read_saved_number(node)
    if not node or not node.getAttribute or octane.A_VALUE == nil then
        return nil
    end
    local ok_value, value = pcall(function()
        return node:getAttribute(octane.A_VALUE)
    end)
    if ok_value and type(value) == "number" then
        return value
    end
    return nil
end
local PIN_VALUE_FALLBACK = {
    textureCm = "Texture cm",
    groupCount = "Groups",
}
local probe_position = { (source_pos[1] or 0) + 720, source_pos[2] or 0 }
if probe and probe.getProperties then
    local ok_props, props = pcall(function()
        return probe:getProperties()
    end)
    if ok_props and type(props) == "table" and type(props.position) == "table" then
        probe_position = props.position
    end
end
if probe then
    for key, label in pairs(PIN_VALUE_NAMES) do
        local number = read_saved_number(first_named(probe, label))
        if number == nil and PIN_VALUE_FALLBACK[key] then
            number = read_saved_number(first_named(probe, PIN_VALUE_FALLBACK[key]))
        end
        if number ~= nil then
            saved_values[key] = number
        end
    end
end
if not probe then
    local ok, created = pcall(function()
        return octane.nodegraph.create{
            type = octane.GT_STANDARD,
            name = graph_name,
            graph = parent,
            position = probe_position,
        }
    end)
    if not ok or not created then
        fail("Could not create PatternProbe. " .. tostring(created))
        return
    end
    probe = created
end
print("[" .. SCRIPT .. "] " .. undo_note)
print("[" .. SCRIPT .. "] " .. tostring(chosen_note))
print("[" .. SCRIPT .. "] node step: " .. tostring(probe_found_note) .. "; " .. (probe_destroy_note or (probe_replaced and "replaced" or "new PatternProbe")))
print("[" .. SCRIPT .. "] pin request: Width 300, Joint 2, Depth 1, Bevel 1")

local function osl_node(name, nodeType, code, x, y)
    local existing = first_named(probe, name)
    if existing and existing.destroy then
        pcall(function()
            existing:destroy()
        end)
    end
    local node, err = ensure_node(probe, name, nodeType, x, y)
    if not node then
        return nil, err
    end
    local ok_code, err_code = compile_osl(node, code)
    if not ok_code then
        return nil, err_code
    end
    return node, nil
end

local projection, err_proj = osl_node("PatternProbe_Projection", octane.NT_PROJ_OSL, PROJECTION_CODE, 200, 0)
if not projection then
    fail("Projection shader failed. " .. tostring(err_proj))
    return
end
local mask, err_mask = osl_node("PatternProbe_Mask", octane.NT_TEX_OSL, MASK_CODE, 200, 200)
if not mask then
    fail("Mask shader failed. " .. tostring(err_mask))
    return
end
local height, err_height = osl_node("PatternProbe_Height", octane.NT_TEX_OSL, HEIGHT_CODE, 200, 640)
if not height then
    fail("Height shader failed. " .. tostring(err_height))
    return
end
local variation, err_variation = osl_node("PatternProbe_Variation", octane.NT_TEX_OSL, VARIATION_CODE, 200, 360)
if not variation then
    fail("Variation shader failed. " .. tostring(err_variation))
    return
end
local uv_node, err_uv = osl_node("PatternProbe_UV", octane.NT_TEX_OSL, UV_CODE, 200, 400)
if not uv_node then
    fail("UV preview failed. " .. tostring(err_uv))
    return
end
local uv_image, err_uvi = osl_node("PatternProbe_UVImage", octane.NT_TEX_OSL, UV_IMAGE_CODE, 200, 560)
if not uv_image then
    fail("Image-style UV preview failed. " .. tostring(err_uvi))
    return
end

local function node_name(node)
    if not node or not node.getProperties then
        return ""
    end
    local ok, props = pcall(function()
        return node:getProperties()
    end)
    if ok and type(props) == "table" and type(props.name) == "string" then
        return props.name
    end
    return ""
end

local function same_node(a, b)
    if not a or not b then
        return false
    end
    if a == b then
        return true
    end
    local na, nb = node_name(a), node_name(b)
    if na == "" or na ~= nb then
        return false
    end
    local function position(node)
        local ok, props = pcall(function()
            return node:getProperties()
        end)
        if ok and type(props) == "table" and type(props.position) == "table" then
            return props.position[1], props.position[2]
        end
        return nil, nil
    end
    local ax, ay = position(a)
    local bx, by = position(b)
    if ax and bx then
        return ax == bx and ay == by
    end
    return true
end

-- 投影著色器的腳位名稱是 unknown。順序與 shader 參數一致，builtin 的 isImageProjection 不露出。
local PROJECTION_PIN_IX = {
    space = 1,
    widthCm = 2,
    heightCm = 3,
    textureCm = 4,
    mode = 5,
    textureMode = 6,
    seed = 7,
    groupCount = 8,
    size1 = 9,
    shift1 = 10,
    rot1 = 11,
    size2 = 12,
    shift2 = 13,
    rot2 = 14,
    size3 = 15,
    shift3 = 16,
    rot3 = 17,
}

local MODE_MAPPER = 'int mode = 0 [[ string label = "Pattern", int min = 0, int max = 3 ]],'
local MODE_PLAIN = 'int mode = 0 [[ string label = "Pattern", int min = 0, int max = 3 ]],'
local mode_link_error = nil

local function connect_osl(target, pinName, linker, valueNode)
    if not target or not linker then
        return false
    end
    local function is_link(node)
        return same_node(node, linker) or same_node(node, valueNode)
    end
    local function reads_link()
        local ok_in, input = pcall(function()
            return target:getInputNode(pinName)
        end)
        if ok_in and is_link(input) then
            return true
        end
        local ok_named, named = pcall(function()
            return target:getConnectedNode(pinName)
        end)
        return ok_named and is_link(named)
    end
    local function restore(pin, prev, had_prev)
        if not had_prev then
            return
        end
        if prev then
            pcall(function()
                target:connectTo(pin, prev)
            end)
        else
            pcall(function()
                target:disconnect(pin)
            end)
        end
    end
    local function try_connect(pin, ix)
        if reads_link() then
            return true
        end
        local had_prev, prev = pcall(function()
            return target:getConnectedNode(pin)
        end)
        pcall(function()
            target:connectTo(pin, linker)
        end)
        if reads_link() then
            return true
        end
        if ix and target.connectToIx then
            pcall(function()
                target:connectToIx(ix, linker)
            end)
            if reads_link() then
                return true
            end
        end
        restore(pin, prev, had_prev)
        return false
    end
    if pinName == "mode" then
        local function mode_pin(info)
            if type(info) ~= "table" or info.isOutput == true or info.isOut == true then
                return false
            end
            local blob = tostring(info.name or "") .. " " .. tostring(info.label or "")
            return blob:find("mode", 1, true) ~= nil or blob:find("Pattern", 1, true) ~= nil
        end
        local function mode_linked()
            if reads_link() then
                return true
            end
            local ok_count, count = pcall(function()
                return target:getPinCount()
            end)
            if not ok_count or type(count) ~= "number" then
                return false
            end
            for ix = 1, count do
                local ok_info, info = pcall(function()
                    return target:getPinInfoIx(ix)
                end)
                if ok_info and mode_pin(info) then
                    local ok_c, connected = pcall(function()
                        return target:getConnectedNodeIx(ix)
                    end)
                    if ok_c and is_link(connected) then
                        return true
                    end
                    local ok_i, input = pcall(function()
                        return target:getInputNodeIx(ix)
                    end)
                    if ok_i and is_link(input) then
                        return true
                    end
                end
            end
            return false
        end
        if mode_linked() then
            return true
        end
        local had_prev, prev = pcall(function()
            return target:getConnectedNode(pinName)
        end)
        local ok_link, err_link = pcall(function()
            target:connectTo(pinName, linker)
        end)
        if not ok_link then
            mode_link_error = tostring(err_link)
        end
        if mode_linked() then
            return true
        end
        local known = target == projection and PROJECTION_PIN_IX.mode or nil
        if known and target.connectToIx then
            local ok_ix, err_ix = pcall(function()
                target:connectToIx(known, linker)
            end)
            if not ok_ix then
                mode_link_error = tostring(err_ix)
            end
            if mode_linked() then
                return true
            end
        end
        if not mode_linked() then
            restore(pinName, prev, had_prev)
        end
        return mode_linked()
    end
    if target == projection then
        local known = PROJECTION_PIN_IX[pinName]
        if not known then
            return false
        end
        local function index_linked()
            local ok_c, connected = pcall(function()
                return target:getConnectedNodeIx(known)
            end)
            if ok_c and is_link(connected) then
                return true
            end
            local ok_i, input = pcall(function()
                return target:getInputNodeIx(known)
            end)
            return ok_i and is_link(input)
        end
        if not index_linked() then
            pcall(function()
                target:connectToIx(known, linker)
            end)
        end
        return index_linked()
    end
    if try_connect(pinName, nil) then
        return true
    end
    local ok_count, count = pcall(function()
        return target:getPinCount()
    end)
    if not ok_count or type(count) ~= "number" then
        return false
    end
    local function pin_matches(info)
        if type(info) ~= "table" or info.isOutput == true or info.isOut == true then
            return false
        end
        local name = type(info.name) == "string" and info.name or ""
        return name == pinName
    end
    for ix = 1, count do
        local ok_info, info = pcall(function()
            return target:getPinInfoIx(ix)
        end)
        if ok_info and pin_matches(info) and info.id ~= nil then
            if try_connect(info.id, ix) then
                return true
            end
        end
    end
    for ix = 1, count do
        local ok_info, info = pcall(function()
            return target:getPinInfoIx(ix)
        end)
        if ok_info and type(info) == "table" and info.id ~= nil and info.isOutput ~= true and info.isOut ~= true then
            if try_connect(info.id, ix) then
                return true
            end
        end
    end
    return false
end

local function float_pin(label, value, minV, maxV, group, sliderMin, sliderMax)
    local info = {
        label = label,
        type = octane.PT_FLOAT,
        defaultNodeType = octane.NT_FLOAT,
        defaultValue = value,
        bounds = { minV, maxV },
        group = group,
    }
    if sliderMin ~= nil and sliderMax ~= nil then
        info.sliderBounds = { sliderMin, sliderMax }
    end
    return info
end

local function choice_pin(label, names, defaultIndex, group, useEnum)
    local info = {
        label = label,
        type = octane.PT_INT,
        defaultNodeType = octane.NT_INT,
        defaultValue = defaultIndex,
        bounds = { 0, #names - 1 },
        group = group,
    }
    if useEnum then
        info.enumValues = names
    end
    return info
end

local function linker_infos(useEnum)
    return {
        choice_pin("Pattern", { "Straight", "Running bond", "Third bond", "Quarter bond" }, 0, "Pattern", useEnum),
        float_pin("Width cm", 60, 0.01, 300, "Pattern"),
        float_pin("Height cm", 30, 0.01, 300, "Pattern"),
        float_pin("Joint cm", 0.3, 0, 2, "Joint"),
        float_pin("Depth cm", 1, 0, 1, "Joint"),
        float_pin("Bevel cm", 0.2, 0, 1, "Joint"),
        choice_pin("Texture", { "Continuous", "Random offset" }, 1, "Texture", false),
        float_pin("Texture scale", 100, 0.01, 300, "Texture"),
        float_pin("Brightness", 0.5, 0, 1, "Texture"),
        float_pin("Seed", 1, 0, 10000, "Texture"),
        float_pin("Texture groups", 2, 2, 3, "Groups"),
        float_pin("Group 1 size", 1, 0.01, 10, "Groups"),
        float_pin("Group 1 shift cm", 0, -300, 300, "Groups"),
        float_pin("Group 1 rotate", 0, -180, 180, "Groups"),
        float_pin("Group 2 size", 0.65, 0.01, 10, "Groups"),
        float_pin("Group 2 shift cm", 30, -300, 300, "Groups"),
        float_pin("Group 2 rotate", 90, -180, 180, "Groups"),
        float_pin("Group 3 size", 1.4, 0.01, 10, "Groups"),
        float_pin("Group 3 shift cm", 0, -300, 300, "Groups"),
        float_pin("Group 3 rotate", -45, -180, 180, "Groups"),
    }
end

local LINKER_KEYS = {
    "mode", "widthCm", "heightCm", "jointCm", "depthCm", "bevelCm",
    "textureMode", "textureCm", "brightness", "seed", "groupCount",
    "size1", "shift1", "rot1", "size2", "shift2", "rot2", "size3", "shift3", "rot3",
}
local LINKER_VALUE = {
    mode = { octane.NT_INT, 0, "Pattern" },
    widthCm = { octane.NT_FLOAT, 60, "Width cm" },
    heightCm = { octane.NT_FLOAT, 30, "Height cm" },
    jointCm = { octane.NT_FLOAT, 0.3, "Joint cm" },
    depthCm = { octane.NT_FLOAT, 1, "Depth cm" },
    bevelCm = { octane.NT_FLOAT, 0.2, "Bevel cm" },
    textureMode = { octane.NT_INT, 1, "Texture" },
    textureCm = { octane.NT_FLOAT, 100, "Texture scale" },
    brightness = { octane.NT_FLOAT, 0.5, "Brightness" },
    seed = { octane.NT_FLOAT, 1, "Seed" },
    groupCount = { octane.NT_FLOAT, 2, "Texture groups" },
    size1 = { octane.NT_FLOAT, 1, "Group 1 size" },
    shift1 = { octane.NT_FLOAT, 0, "Group 1 shift cm" },
    rot1 = { octane.NT_FLOAT, 0, "Group 1 rotate" },
    size2 = { octane.NT_FLOAT, 0.65, "Group 2 size" },
    shift2 = { octane.NT_FLOAT, 30, "Group 2 shift cm" },
    rot2 = { octane.NT_FLOAT, 90, "Group 2 rotate" },
    size3 = { octane.NT_FLOAT, 1.4, "Group 3 size" },
    shift3 = { octane.NT_FLOAT, 0, "Group 3 shift cm" },
    rot3 = { octane.NT_FLOAT, -45, "Group 3 rotate" },
}

local function pin_value_node(linker, key)
    local spec = LINKER_VALUE[key]
    if not spec or not linker or not octane.P_INPUT then
        return linker
    end
    local ok_existing, existing = pcall(function()
        return linker:getConnectedNode(octane.P_INPUT)
    end)
    if ok_existing and existing then
        return existing
    end
    local nodeType, value, label = spec[1], spec[2], spec[3]
    local created = nil
    local ok_new, node = pcall(function()
        return octane.node.create{
            type = nodeType,
            name = label,
            pinOwnerNode = linker,
            pinOwnerId = octane.P_INPUT,
        }
    end)
    if ok_new and node then
        created = node
    else
        created = ensure_node(probe, label, nodeType, -420, 0)
        if created then
            pcall(function()
                linker:connectTo(octane.P_INPUT, created)
            end)
        end
    end
    if not created then
        return linker
    end
    set_value(created, value)
    return created
end

local function targets_for(key)
    if key == "mode" or key == "widthCm" or key == "heightCm" then
        return { projection, mask, height, variation }
    end
    if key == "jointCm" then
        return { mask, height }
    end
    if key == "depthCm" or key == "bevelCm" then
        return { height }
    end
    if key == "brightness" then
        return { variation }
    end
    if key == "seed" then
        return { projection, variation }
    end
    return { projection }
end

local linker_note = "outer pins were not created"
local linkers = nil
local has_linkers = false
pcall(function()
    has_linkers = type(probe.setInputLinkers) == "function"
end)
local function with_material_input(infos)
    local copy = {}
    for index, info in ipairs(infos) do
        copy[index] = info
    end
    copy[#copy + 1] = {
        label = "Material",
        type = octane.PT_MATERIAL,
        defaultNodeType = octane.NT_MAT_UNIVERSAL,
        group = "Material",
    }
    return copy
end

local function drop_named_pins(names)
    local present = {}
    for _, old_name in ipairs(names) do
        if first_named(probe, old_name) then
            present[old_name] = true
        end
    end
    local ok_items, items = pcall(function()
        return probe:getOwnedItems()
    end)
    if ok_items and type(items) == "table" then
        local doomed = {}
        for _, item in pairs(items) do
            if present[selection_name(item)] and item.destroy then
                doomed[#doomed + 1] = item
            end
        end
        for _, item in ipairs(doomed) do
            pcall(function()
                item:destroy()
            end)
        end
    end
    local notes = {}
    for _, old_name in ipairs(names) do
        if present[old_name] then
            if first_named(probe, old_name) then
                notes[#notes + 1] = old_name .. " remained"
            else
                notes[#notes + 1] = "removed " .. old_name
            end
        end
    end
    return notes
end

local renamed_pins = {}
if has_linkers then
    renamed_pins = drop_named_pins({ "Texture cm", "Groups" })
    local ok_enum, enum_inputs = pcall(function()
        return probe:setInputLinkers(with_material_input(linker_infos(true)))
    end)
    if ok_enum and type(enum_inputs) == "table" then
        linkers = enum_inputs
        linker_note = "outer pins ready"
    else
        local ok_int, int_inputs = pcall(function()
            return probe:setInputLinkers(with_material_input(linker_infos(false)))
        end)
        if ok_int and type(int_inputs) == "table" then
            linkers = int_inputs
            linker_note = "outer pins ready as numbers"
        else
            linker_note = "outer pins failed: " .. tostring(enum_inputs)
        end
    end
end

local missed_proj = {}
local missed_mask = {}
local missed_height = {}
local missed_variation = {}
local missed_by_node = {
    [projection] = missed_proj,
    [mask] = missed_mask,
    [height] = missed_height,
    [variation] = missed_variation,
}
local value_count = 0
local link_hits = 0
local link_attempts = 0
local DRAG_BOUNDS = {
    widthCm = { 0.01, 300 },
    heightCm = { 0.01, 300 },
    jointCm = { 0, 2 },
    depthCm = { 0, 1 },
    bevelCm = { 0, 1 },
    textureCm = { 0.01, 300 },
    shift1 = { -300, 300 },
    shift2 = { -300, 300 },
    shift3 = { -300, 300 },
}
local PATTERN_NAMES = { "Straight", "Running bond", "Third bond", "Quarter bond" }

local function set_attr(node, attr, value)
    if not node or attr == nil or not node.setAttribute then
        return false
    end
    local ok = pcall(function()
        node:setAttribute(attr, value, false)
    end)
    return ok
end

local function apply_range(node, minV, maxV)
    local min_attr = octane.A_MIN or octane.A_MIN_VALUE
    local max_attr = octane.A_MAX or octane.A_MAX_VALUE
    if min_attr == nil or max_attr == nil then
        return false
    end
    return set_attr(node, min_attr, minV) and set_attr(node, max_attr, maxV)
end

local function apply_enum(node, names)
    if not node then
        return false
    end
    local attrs = {}
    if octane.A_ENUM_VALUES ~= nil then
        attrs[#attrs + 1] = octane.A_ENUM_VALUES
    end
    if octane.A_ENUM ~= nil then
        attrs[#attrs + 1] = octane.A_ENUM
    end
    for _, attr in ipairs(attrs) do
        if set_attr(node, attr, names) then
            return true
        end
    end
    return false
end

local function current_number(node)
    if not node or not node.getAttribute or octane.A_VALUE == nil then
        return nil
    end
    local ok, value = pcall(function()
        return node:getAttribute(octane.A_VALUE)
    end)
    if ok and type(value) == "number" then
        return value
    end
    return nil
end

local function destroy_node(node)
    if not node or not node.destroy then
        return false
    end
    local ok = pcall(function()
        node:destroy()
    end)
    return ok
end

if probe_replaced then
    linker_note = "PatternProbe node replaced"
end
if probe_destroy_note then
    linker_note = linker_note .. ", " .. probe_destroy_note
end

local bounds_ok = 0
local bounds_tried = 0
local pattern_enum_note = nil
if linkers then
    for index, key in ipairs(LINKER_KEYS) do
        local linker = linkers[index]
        local source = pin_value_node(linker, key)
        if source and source ~= linker then
            value_count = value_count + 1
            local saved = saved_values[key]
            if saved ~= nil then
                local range_now = DRAG_BOUNDS[key]
                if range_now then
                    saved = math.max(range_now[1], math.min(range_now[2], saved))
                end
                set_value(source, saved)
            end
        end
        local range = DRAG_BOUNDS[key]
        if not probe_replaced and range then
            bounds_tried = bounds_tried + 1
            local wrote = false
            if source and source ~= linker then
                wrote = apply_range(source, range[1], range[2])
                local number = current_number(source)
                if number and (number < range[1] or number > range[2]) then
                    set_value(source, math.max(range[1], math.min(range[2], number)))
                end
            end
            if apply_range(linker, range[1], range[2]) then
                wrote = true
            end
            if wrote then
                bounds_ok = bounds_ok + 1
            end
        end
        if key == "mode" and not probe_replaced then
            if apply_enum(linker, PATTERN_NAMES) or apply_enum(source, PATTERN_NAMES) then
                pattern_enum_note = "pattern dropdown set"
            end
        end
        if linker then
            for _, target in ipairs(targets_for(key)) do
                link_attempts = link_attempts + 1
                if connect_osl(target, key, linker, source) then
                    link_hits = link_hits + 1
                else
                    local bucket = missed_by_node[target]
                    bucket[#bucket + 1] = key
                end
            end
        end
    end
    local function list_has_mode(bucket)
        for _, item in ipairs(bucket) do
            if item == "mode" then
                return true
            end
        end
        return false
    end
    if list_has_mode(missed_proj) or list_has_mode(missed_mask) or list_has_mode(missed_height) or list_has_mode(missed_variation) then
        local function without_mapper(code)
            local start_at, end_at = code:find(MODE_MAPPER, 1, true)
            if not start_at then
                return code
            end
            return code:sub(1, start_at - 1) .. MODE_PLAIN .. code:sub(end_at + 1)
        end
        compile_osl(projection, without_mapper(PROJECTION_CODE))
        compile_osl(mask, without_mapper(MASK_CODE))
        compile_osl(height, without_mapper(HEIGHT_CODE))
        compile_osl(variation, without_mapper(VARIATION_CODE))
        local mode_linker = linkers[1]
        local mode_source = pin_value_node(mode_linker, "mode")
        local function repair(target, bucket)
            if connect_osl(target, "mode", mode_linker, mode_source) then
                link_hits = link_hits + 1
                for index = #bucket, 1, -1 do
                    if bucket[index] == "mode" then
                        table.remove(bucket, index)
                    end
                end
            elseif mode_link_error then
                bucket[#bucket + 1] = mode_link_error
            end
        end
        repair(projection, missed_proj)
        repair(mask, missed_mask)
        repair(height, missed_height)
        repair(variation, missed_variation)
        pattern_enum_note = "pattern dropdown was not accepted"
    end
    linker_note = linker_note .. ", value nodes " .. tostring(value_count)
        .. ", parameter links " .. tostring(link_hits) .. "/" .. tostring(link_attempts)
    if bounds_ok > 0 then
        linker_note = linker_note .. ", drag bounds " .. tostring(bounds_ok) .. "/" .. tostring(bounds_tried)
    end
    if pattern_enum_note then
        linker_note = linker_note .. ", " .. pattern_enum_note
    end
    if renamed_pins and #renamed_pins > 0 then
        linker_note = linker_note .. ", " .. table.concat(renamed_pins, ", ")
    end
end

local space_node = ensure_node(probe, "Space", octane.NT_FLOAT, -300, 0)
if space_node then
    set_value(space_node, 0)
    connect_osl(projection, "space", space_node)
    connect_osl(mask, "space", space_node)
    connect_osl(height, "space", space_node)
    connect_osl(variation, "space", space_node)
end
connect_pin(uv_node, "projection", projection)
connect_pin(uv_image, "projection", projection)

local checks, err_checks = ensure_node(probe, "PatternProbe_Checks", octane.NT_TEX_CHECKS, 520, 0)
local checks_note = "not created"
if checks then
    local ok_checks, err_link = connect_pin(checks, "projection", projection)
    if ok_checks then
        pcall(function() checks:evaluate() end)
        checks_note = "connected"
    else
        local _, pins = pin_report(checks)
        checks_note = "projection pin rejected (" .. tostring(err_link) .. "); pins: " .. pins
    end
else
    checks_note = tostring(err_checks)
end

local function nt_by(pred)
    for key, value in pairs(octane) do
        if type(key) == "string" and type(value) == "number" and pred(key) then
            return value, key
        end
    end
    return nil, nil
end

local out_type = nt_by(function(key)
    return key:sub(1, 6) == "NT_OUT" and key:find("PROJ", 1, true) ~= nil
end)
local in_type = nt_by(function(key)
    return key:sub(1, 5) == "NT_IN" and key:find("PROJ", 1, true) ~= nil
end)

local proj_out = nil
if out_type then
    proj_out = ensure_node(probe, "Projection out", out_type, 520, 80)
    if proj_out then
        connect_pin(proj_out, "input", projection)
        if octane.P_INPUT then
            pcall(function()
                proj_out:connectTo(octane.P_INPUT, projection)
            end)
        end
    end
end

local tex_out_type = octane.NT_OUT_TEXTURE
if type(tex_out_type) ~= "number" then
    tex_out_type = nt_by(function(key)
        return key == "NT_OUT_TEX" or key == "NT_OUT_TEXTURE"
    end)
end
if type(tex_out_type) ~= "number" then
    tex_out_type = nt_by(function(key)
        return key:sub(1, 6) == "NT_OUT" and key:find("TEX", 1, true) ~= nil and key:find("PROJ", 1, true) == nil
    end)
end

local function texture_output(name, source, x, y)
    if type(tex_out_type) ~= "number" or not source then
        return nil
    end
    local node = ensure_node(probe, name, tex_out_type, x, y)
    if not node then
        return nil
    end
    connect_pin(node, "input", source)
    if octane.P_INPUT then
        pcall(function()
            node:connectTo(octane.P_INPUT, source)
        end)
    end
    return node
end

local mask_out = texture_output("Mask out", mask, 700, 200)
local shade_out = texture_output("Shade out", variation, 700, 360)
local height_out = texture_output("Height out", height, 700, 640)

local function item_graph(item, depth)
    if not item or depth > 4 or item == probe or item == parent then
        return nil
    end
    local ok, mats = pcall(function()
        return item:findNodes(octane.NT_MAT_UNIVERSAL)
    end)
    if ok and type(mats) == "table" and mats[1] then
        return item
    end
    local ok_props, props = pcall(function()
        return item:getProperties()
    end)
    local owner = ok_props and type(props) == "table" and props.graphOwner or nil
    if owner and owner ~= item then
        return item_graph(owner, depth + 1)
    end
    return nil
end

local function owner_of(node)
    if not node or not node.getProperties then
        return nil
    end
    local ok, props = pcall(function()
        return node:getProperties()
    end)
    if ok and type(props) == "table" and props.graphOwner and props.graphOwner ~= node then
        return props.graphOwner
    end
    return nil
end

local function pin_owned_by(node, owner)
    if not node or not owner or not node.getProperties then
        return false
    end
    local ok, props = pcall(function()
        return node:getProperties()
    end)
    return ok and type(props) == "table" and props.pinOwnerNode == owner
end

local function graph_containing(node)
    if not node or not parent or not parent.getOwnedItems then
        return nil
    end
    local ok, items = pcall(function()
        return parent:getOwnedItems()
    end)
    if not ok or type(items) ~= "table" then
        return nil
    end
    for _, item in ipairs(items) do
        if item ~= probe and item ~= parent and item ~= node then
            local ok_mats, mats = pcall(function()
                return item:findNodes(octane.NT_MAT_UNIVERSAL)
            end)
            if ok_mats and type(mats) == "table" then
                for _, mat in ipairs(mats) do
                    if mat == node or same_node(mat, node) then
                        return item
                    end
                end
            end
        end
    end
    return nil
end

local function host_from(node, linker)
    if not node or node == probe or node == parent or pin_owned_by(node, linker) then
        return nil
    end
    if owner_of(node) == probe then
        return nil
    end
    local host = item_graph(node, 0)
    if host then
        return host
    end
    local owner = owner_of(node)
    if owner then
        host = item_graph(owner, 0)
        if host then
            return host
        end
    end
    return graph_containing(node)
end

local function nodes_on_pin(node, pin)
    local found = {}
    if not node or pin == nil then
        return found
    end
    local ok_in, input = pcall(function()
        return node:getInputNode(pin)
    end)
    if ok_in and input then
        found[#found + 1] = input
    end
    local ok_c, linked = pcall(function()
        return node:getConnectedNode(pin)
    end)
    if ok_c and linked then
        found[#found + 1] = linked
    end
    return found
end

local function only_material_graph()
    if not parent or not parent.getOwnedItems then
        return nil, "material graphs: none"
    end
    local ok, items = pcall(function()
        return parent:getOwnedItems()
    end)
    if not ok or type(items) ~= "table" then
        return nil, "material graphs: none"
    end
    local found = {}
    for _, item in ipairs(items) do
        if item ~= probe and item ~= parent then
            local host = item_graph(item, 0)
            if host and host ~= probe then
                found[#found + 1] = host
            end
        end
    end
    local function image_count(host)
        local ok_images, images = pcall(function()
            return host:findNodes(octane.NT_TEX_IMAGE)
        end)
        if ok_images and type(images) == "table" then
            return #images
        end
        return 0
    end
    local function host_name(host)
        local name = node_name(host)
        if name == "" then
            return "unnamed"
        end
        return name
    end
    local with_images = {}
    for _, host in ipairs(found) do
        if image_count(host) > 0 then
            with_images[#with_images + 1] = host
        end
    end
    local pool = found
    if #with_images > 0 then
        pool = with_images
    end
    if #pool == 1 then
        return pool[1], "only material graph " .. host_name(pool[1])
    end
    local names = {}
    for _, host in ipairs(pool) do
        names[#names + 1] = host_name(host)
    end
    if #names == 0 then
        return nil, "material graphs: none"
    end
    return nil, "material graphs: " .. table.concat(names, ", ")
end

local function external_material(linker, out_node)
    local function consider(node, via)
        local host = host_from(node, linker)
        if host then
            return host, via
        end
        return nil, nil
    end
    local function scan(node, via, every_pin)
        if not node or not node.getPinCount then
            return nil, nil
        end
        local ok_count, count = pcall(function()
            return node:getPinCount()
        end)
        if not ok_count or type(count) ~= "number" then
            return nil, nil
        end
        for ix = 1, count do
            local ok_info, info = pcall(function()
                return node:getPinInfoIx(ix)
            end)
            local is_output = ok_info and type(info) == "table" and (info.isOutput == true or info.isOut == true)
            local is_material = ok_info and type(info) == "table" and octane.PT_MATERIAL and info.type == octane.PT_MATERIAL
            local blob = ""
            if ok_info and type(info) == "table" then
                blob = tostring(info.label or "") .. " " .. tostring(info.name or "")
            end
            if every_pin or is_material or blob:find("Material", 1, true) or node == linker then
                if not is_output then
                    local ok_in, input = pcall(function()
                        return node:getInputNodeIx(ix)
                    end)
                    local host = ok_in and select(1, consider(input, via)) or nil
                    if host then
                        return host, via
                    end
                    local ok_c, linked = pcall(function()
                        return node:getConnectedNodeIx(ix)
                    end)
                    host = ok_c and select(1, consider(linked, via)) or nil
                    if host then
                        return host, via
                    end
                end
            end
        end
        return nil, nil
    end
    if linker and linker.evaluate then
        pcall(function()
            linker:evaluate()
        end)
    end
    local host, via = scan(probe, "graph pin", true)
    if host then
        return host, via
    end
    if out_node then
        for _, pin in ipairs({ octane.P_INPUT, "input" }) do
            if pin then
                for _, node in ipairs(nodes_on_pin(out_node, pin)) do
                    host = select(1, consider(node, "output"))
                    if host then
                        return host, "output"
                    end
                    for _, pin2 in ipairs({ octane.P_INPUT, "input" }) do
                        if pin2 then
                            for _, deeper in ipairs(nodes_on_pin(node, pin2)) do
                                host = select(1, consider(deeper, "output chain"))
                                if host then
                                    return host, "output chain"
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    if linker then
        local pins = {}
        if octane.P_INPUT then
            pins[#pins + 1] = octane.P_INPUT
        end
        pins[#pins + 1] = "input"
        for _, pin in ipairs(pins) do
            for _, node in ipairs(nodes_on_pin(linker, pin)) do
                host = select(1, consider(node, "linker"))
                if host then
                    return host, "linker"
                end
            end
        end
        host, via = scan(linker, "linker pin")
        if host then
            return host, via
        end
        local seen = "empty"
        local ok_seen, seen_node = pcall(function()
            return linker:getInputNode(octane.P_INPUT or "input")
        end)
        if ok_seen and seen_node then
            seen = node_name(seen_node)
            if seen == "" then
                seen = "unnamed"
            end
            local owner = owner_of(seen_node)
            if owner then
                local owner_name = node_name(owner)
                if owner_name ~= "" then
                    seen = seen .. " in " .. owner_name
                end
            end
        end
    end
    local only_host, only_note = only_material_graph()
    if only_host then
        return only_host, only_note
    end
    return nil, only_note or "none"
end

local function selected_graph()
    local ok, sel = pcall(function()
        return octane.project.getSelection()
    end)
    if not ok or type(sel) ~= "table" then
        return nil
    end
    for _, item in ipairs(sel) do
        local graph = item_graph(item, 0)
        if graph then
            return graph
        end
    end
    return nil
end

local function pin_id(node, label)
    local ok_count, count = pcall(function()
        return node:getPinCount()
    end)
    if not ok_count or type(count) ~= "number" then
        return label
    end
    for ix = 1, count do
        local ok_info, info = pcall(function()
            return node:getPinInfoIx(ix)
        end)
        if ok_info and type(info) == "table" then
            local blob = tostring(info.label or "") .. " " .. tostring(info.name or "")
            if blob:find(label, 1, true) then
                return info.id or info.name or label
            end
        end
    end
    return label
end

local material_linker = linkers and linkers[#LINKER_KEYS + 1] or nil
local material_out_node = nil
local material_out_note = "material output was not created"
if octane.NT_OUT_MATERIAL and material_linker then
    local out_node = ensure_node(probe, "PatternProbe_Out", octane.NT_OUT_MATERIAL, 520, 560)
    material_out_node = out_node
    if out_node then
        local passed = connect_pin(out_node, "input", material_linker)
        if not passed and octane.P_INPUT then
            passed = connect_pin(out_node, octane.P_INPUT, material_linker)
        end
        if passed then
            pcall(function() out_node:evaluate() end)
            material_out_note = "material output passes the Material input through"
        else
            material_out_note = "material output could not read the Material input"
        end
    end
end
local host, material_via = chosen_host, chosen_note

local borrow_note = "connect an Auto PBR node to Material, then run Pattern Probe again"
if not host and type(material_via) == "string" and material_via ~= "none" and material_via ~= "linker" then
    borrow_note = material_via
end
if host and in_type and proj_out then
    local proj_in = first_named(host, "Pattern projection")
    if not proj_in then
        local ok_in, created = pcall(function()
            return octane.node.create{
                type = in_type,
                name = "Pattern projection",
                graphOwner = host,
                position = { -400, 0 },
            }
        end)
        if ok_in then
            proj_in = created
        end
    end
    local proj_pt = nil
    for key, value in pairs(octane) do
        if type(key) == "string" and type(value) == "number" and key:sub(1, 3) == "PT_" and key:find("PROJ", 1, true) then
            proj_pt = value
            break
        end
    end
    local function graph_pins(node)
        local list = {}
        local ok_count, count = pcall(function()
            return node:getPinCount()
        end)
        if not ok_count or type(count) ~= "number" then
            return list
        end
        for ix = 1, count do
            local ok_info, info = pcall(function()
                return node:getPinInfoIx(ix)
            end)
            if ok_info and type(info) == "table" then
                list[#list + 1] = {
                    ix = ix,
                    id = info.id,
                    name = tostring(info.name or ""),
                    label = tostring(info.label or ""),
                    type = info.type,
                    output = info.isOutput == true or info.isOut == true,
                }
            end
        end
        return list
    end
    local function pin_text(pin)
        local kind = pin.output and "out" or "in"
        local title = pin.label
        if title == "" then
            title = pin.name
        end
        if title == "" then
            title = tostring(pin.ix)
        end
        return kind .. " " .. title
    end
    local host_pins = graph_pins(host)
    local probe_pins = graph_pins(probe)
    local connect_note = "no matching pins"
    local connect_ok = false
    local function try_call(label, fn)
        local ok, err = pcall(fn)
        if ok then
            connect_ok = true
            connect_note = label
            return true
        end
        connect_note = label .. " failed: " .. tostring(err)
        return false
    end
    for _, inp in ipairs(host_pins) do
        local blob = inp.label .. " " .. inp.name
        local is_proj_in = (not inp.output) and (inp.type == proj_pt or blob:find("Pattern", 1, true) or blob:find("projection", 1, true))
        if is_proj_in then
            for _, outp in ipairs(probe_pins) do
                local out_blob = outp.label .. " " .. outp.name
                local is_proj_out = outp.output and (outp.type == proj_pt or out_blob:find("Projection", 1, true) or out_blob:find("projection", 1, true))
                if is_proj_out and inp.id ~= nil and outp.id ~= nil then
                    if try_call("graph pins", function()
                        host:connectTo(inp.id, probe, outp.id)
                    end) then
                        break
                    end
                    if proj_in and octane.P_INPUT and try_call("linker pin", function()
                        proj_in:connectTo(octane.P_INPUT, probe, outp.id)
                    end) then
                        break
                    end
                end
            end
        end
        if connect_ok then
            break
        end
    end
    if not connect_ok and proj_in and proj_out and octane.P_INPUT then
        local node_tries = {
            { "output node", function()
                proj_in:connectTo(octane.P_INPUT, proj_out)
            end },
            { "output node ix", function()
                proj_in:connectToIx(1, proj_out)
            end },
            { "graph plus output", function()
                proj_in:connectTo(octane.P_INPUT, probe, proj_out)
            end },
            { "graph plus name", function()
                proj_in:connectTo(octane.P_INPUT, probe, "Projection out")
            end },
        }
        if octane.P_OUTPUT then
            node_tries[#node_tries + 1] = { "graph plus P_OUTPUT", function()
                proj_in:connectTo(octane.P_INPUT, probe, octane.P_OUTPUT)
            end }
        end
        for _, item in ipairs(node_tries) do
            if try_call(item[1], item[2]) then
                break
            end
        end
    end
    local retargeted = 0
    if connect_ok and proj_in then
        local function node_kind(node)
            if not node or not node.getProperties then
                return nil
            end
            local ok_props, props = pcall(function()
                return node:getProperties()
            end)
            if ok_props and type(props) == "table" then
                return props.type
            end
            return nil
        end
        local function linked_texture(node)
            if not node then
                return nil
            end
            local ok_now, now = pcall(function()
                return node:getConnectedNode("texture")
            end)
            if ok_now then
                return now
            end
            return nil
        end
        local function wrapper_image(node)
            if node_kind(node) == octane.NT_TEX_IMAGE then
                return node
            end
            local kind = node_kind(node)
            local named = selection_name(node)
            local wraps = (octane.NT_TEX_COLORCORRECTION and kind == octane.NT_TEX_COLORCORRECTION)
                or (octane.NT_TEX_GRADIENT and kind == octane.NT_TEX_GRADIENT)
                or named == "Color correction"
                or named == "Gradient map"
            if not wraps then
                return nil
            end
            local behind = linked_texture(node)
            if node_kind(behind) == octane.NT_TEX_IMAGE then
                return behind
            end
            return nil
        end
        local mats = {}
        local images = {}
        pcall(function()
            mats = host:findNodes(octane.NT_MAT_UNIVERSAL) or {}
            images = host:findNodes(octane.NT_TEX_IMAGE) or {}
        end)
        local mat = mats[1]
        if mat then
            for _, image in ipairs(images) do
                for _, pin in ipairs({ "albedo", "roughness", "normal" }) do
                    local ok_src, src = pcall(function()
                        return mat:getConnectedNode(pin)
                    end)
                    if ok_src and (src == image or same_node(wrapper_image(src), image)) then
                        local previous = nil
                        pcall(function()
                            previous = image:getConnectedNode("projection")
                        end)
                        local pointed = connect_pin(image, "projection", proj_in)
                        local now = nil
                        pcall(function()
                            now = image:getConnectedNode("projection")
                        end)
                        if pointed and (now == proj_in or same_node(now, proj_in)) then
                            retargeted = retargeted + 1
                            pcall(function()
                                image:disconnect("transform")
                            end)
                        elseif previous then
                            pcall(function()
                                image:connectTo("projection", previous)
                            end)
                        end
                    end
                end
            end
        end
    end
    local surface_note = "surface left unchanged"
    local tex_in_type = octane.NT_IN_TEXTURE
    if type(tex_in_type) ~= "number" then
        tex_in_type = nt_by(function(key)
            return key:sub(1, 6) == "NT_IN_" and key:find("TEX", 1, true) ~= nil and key:find("PROJ", 1, true) == nil
        end)
    end
    local function node_type_of(node)
        if not node or not node.getProperties then
            return nil
        end
        local ok_props, props = pcall(function()
            return node:getProperties()
        end)
        if ok_props and type(props) == "table" then
            return props.type
        end
        return nil
    end
    local function connected_to(node, pin)
        if not node or pin == nil then
            return nil
        end
        local ok_now, now = pcall(function()
            return node:getConnectedNode(pin)
        end)
        if ok_now then
            return now
        end
        return nil
    end
    local function link_across(input_node, source)
        if not input_node or not source or not octane.P_INPUT then
            return false, "missing"
        end
        local ok_link, err_link = pcall(function()
            input_node:connectTo(octane.P_INPUT, source)
        end)
        if ok_link then
            return true, nil
        end
        local text = tostring(err_link):lower()
        if text:find("already", 1, true) then
            return true, nil
        end
        return false, tostring(err_link)
    end
    local function host_texture_input(name, x, y)
        local existing = first_named(host, name)
        if existing then
            return existing
        end
        if not tex_in_type then
            return nil
        end
        local ok_new, created = pcall(function()
            return octane.node.create{
                type = tex_in_type,
                name = name,
                graphOwner = host,
                position = { x, y },
            }
        end)
        if ok_new then
            return created
        end
        return nil
    end
    local function pin_matches_source(node, pin, source)
        local now = connected_to(node, pin)
        return now == source or same_node(now, source)
    end
    local function connect_checked(node, pin, source)
        local ok_link = pcall(function()
            node:connectTo(pin, source)
        end)
        return ok_link and pin_matches_source(node, pin, source)
    end
    if tex_in_type and octane.NT_TEX_MIX and octane.NT_TEX_MULTIPLY then
        local mats = {}
        pcall(function()
            mats = host:findNodes(octane.NT_MAT_UNIVERSAL) or {}
        end)
        local mat = mats[1]
        local mask_in = host_texture_input("Pattern mask", -400, 120)
        local shade_in = host_texture_input("Pattern shade", -400, 240)
        local height_in = host_texture_input("Pattern height", -400, 360)
        local mask_ok, mask_err = link_across(mask_in, mask_out)
        local shade_ok, shade_err = link_across(shade_in, shade_out)
        local height_ok, height_err = link_across(height_in, height_out)
        local albedo_image = nil
        local shade_source = nil
        local function image_of(node)
            if node_type_of(node) == octane.NT_TEX_IMAGE then
                return node
            end
            return nil
        end
        local function take_albedo(node)
            local image = image_of(node)
            if image then
                albedo_image = image
                shade_source = image
                return true
            end
            if not node then
                return false
            end
            local kind = node_type_of(node)
            local named = selection_name(node)
            local correction = (octane.NT_TEX_COLORCORRECTION and kind == octane.NT_TEX_COLORCORRECTION) or named == "Color correction"
            if not correction then
                return false
            end
            local behind = connected_to(node, "texture")
            if image_of(behind) then
                albedo_image = behind
                shade_source = node
                return true
            end
            return false
        end
        if mat then
            take_albedo(connected_to(mat, "albedo"))
        end
        if not albedo_image then
            local shade_node = first_named(host, "PatternProbe_Shade")
            take_albedo(shade_node and connected_to(shade_node, "texture1") or nil)
        end
        if mat and albedo_image and mask_ok and shade_ok and mask_in and shade_in then
            local gray_type = octane.NT_TEX_RGB or octane.NT_TEX_FLOAT
            local gray = gray_type and ensure_node(host, "PatternProbe_JointGray", gray_type, -180, 80) or nil
            if gray then
                if gray_type == octane.NT_TEX_RGB then
                    set_value(gray, { 0.15, 0.15, 0.15 })
                else
                    set_value(gray, 0.15)
                end
            end
            local shade_mul = ensure_node(host, "PatternProbe_Shade", octane.NT_TEX_MULTIPLY, -180, 200)
            local joint_mix = ensure_node(host, "PatternProbe_JointMix", octane.NT_TEX_MIX, -180, 320)
            local shaded = false
            if shade_mul and connect_checked(shade_mul, "texture1", shade_source or albedo_image) and connect_checked(shade_mul, "texture2", shade_in) then
                shaded = true
            end
            local mixed = false
            if shaded and gray and joint_mix
                and connect_checked(joint_mix, "texture1", gray)
                and connect_checked(joint_mix, "texture2", shade_mul)
                and connect_checked(joint_mix, "amount", mask_in)
                and connect_checked(mat, "albedo", joint_mix) then
                mixed = true
            end
            local bump_note = "bump not connected"
            if height_ok and height_in and connect_checked(mat, "bump", height_in) then
                bump_note = "bump connected"
                local ok_count, count = pcall(function()
                    return mat:getPinCount()
                end)
                if ok_count and type(count) == "number" then
                    for ix = 1, count do
                        local ok_info, info = pcall(function()
                            return mat:getPinInfoIx(ix)
                        end)
                        if ok_info and type(info) == "table" then
                            local blob = string.lower(tostring(info.label or "") .. " " .. tostring(info.name or ""))
                            if blob:find("bump", 1, true) and blob:find("height", 1, true) then
                                local pin = info.id or info.name
                                local current = nil
                                pcall(function()
                                    current = mat:getPinValue(pin)
                                end)
                                local number = nil
                                if type(current) == "number" then
                                    number = current
                                elseif type(current) == "table" and type(current[1]) == "number" then
                                    number = current[1]
                                end
                                if number == nil or math.abs(number - 0.001) < 0.0001 then
                                    pcall(function()
                                        mat:setPinValue(pin, 1)
                                    end)
                                    bump_note = "bump height 1 cm"
                                else
                                    bump_note = "bump height left at " .. tostring(number)
                                end
                                break
                            end
                        end
                    end
                end
            elseif not height_ok then
                bump_note = "height link failed: " .. tostring(height_err)
            end
            if mixed then
                surface_note = "joint gray 0.15, shade on albedo, " .. bump_note
            else
                surface_note = "surface wiring failed"
                if not shade_ok then
                    surface_note = surface_note .. ", shade " .. tostring(shade_err)
                end
                if not mask_ok then
                    surface_note = surface_note .. ", mask " .. tostring(mask_err)
                end
            end
        else
            local reason = {}
            if not mat then
                reason[#reason + 1] = "no material"
            end
            if not albedo_image then
                reason[#reason + 1] = "no albedo image"
            end
            if not mask_ok then
                reason[#reason + 1] = "mask " .. tostring(mask_err)
            end
            if not shade_ok then
                reason[#reason + 1] = "shade " .. tostring(shade_err)
            end
            if not height_ok then
                reason[#reason + 1] = "height " .. tostring(height_err)
            end
            if not mask_out or not shade_out or not height_out then
                reason[#reason + 1] = "texture output was not created"
            end
            if #reason > 0 then
                surface_note = "surface left unchanged: " .. table.concat(reason, ", ")
            end
        end
    else
        surface_note = "texture input or mix type was not found"
    end
    local host_brief = {}
    for _, pin in ipairs(host_pins) do
        host_brief[#host_brief + 1] = pin_text(pin)
    end
    local probe_brief = {}
    for _, pin in ipairs(probe_pins) do
        if pin.output then
            probe_brief[#probe_brief + 1] = pin_text(pin)
        end
    end
    if #host_brief > 8 then
        host_brief = { tostring(#host_pins) .. " pins" }
    end
    borrow_note = tostring(material_via or "material")
        .. ", connect " .. connect_note
        .. ", host [" .. table.concat(host_brief, ", ") .. "]"
        .. ", probe out [" .. table.concat(probe_brief, ", ") .. "]"
        .. ", retargeted " .. tostring(retargeted)
        .. ", " .. surface_note
elseif host and not in_type then
    borrow_note = "projection input type was not found"
elseif host and not proj_out then
    borrow_note = "projection output type was not found"
end

local outputs_node, outputs_err = osl_node("PatternProbe_Outputs", octane.NT_TEX_OSL, OUTPUTS_CODE, 520, 720)
local output_count = 0
local output_pins = "compile failed: " .. tostring(outputs_err)
if outputs_node then
    output_count, output_pins = pin_report(outputs_node)
end

local _, proj_pins = pin_report(projection)
local _, mask_pins = pin_report(mask)

print("[" .. SCRIPT .. "] Built PatternProbe.")
print("[" .. SCRIPT .. "] " .. linker_note .. ". Select PatternProbe without entering it.")
print("[" .. SCRIPT .. "] " .. material_out_note)
print("[" .. SCRIPT .. "] " .. borrow_note)
print("[" .. SCRIPT .. "] Pattern 0 straight, 1 running bond, 2 third bond, 3 quarter bond. Texture 0 continuous, 1 random offset.")
print("[" .. SCRIPT .. "] Texture groups 2 or 3. Group size multiplies Texture scale. Rotation turns the sample, not the normal vector.")
print("[" .. SCRIPT .. "] This run points the connected material's albedo, roughness and normal at PatternProbe's projection.")
print("[" .. SCRIPT .. "] Corners switch axis and are not seamless. Opposite faces flip one axis.")
print("[" .. SCRIPT .. "] Projection pins: " .. proj_pins)
print("[" .. SCRIPT .. "] Mask pins: " .. mask_pins)
local function input_seen(node, pinName)
    local ok, input = pcall(function()
        return node:getInputNode(pinName)
    end)
    if not ok or not input then
        return "empty"
    end
    local name = node_name(input)
    if name == "" then
        return "unnamed"
    end
    return name
end
local function index_seen(node, ix)
    local ok, input = pcall(function()
        return node:getConnectedNodeIx(ix)
    end)
    if not ok or not input then
        ok, input = pcall(function()
            return node:getInputNodeIx(ix)
        end)
    end
    if not ok or not input then
        return "empty"
    end
    local name = node_name(input)
    if name == "" then
        return "unnamed"
    end
    return name
end
if #missed_proj > 0 or #missed_mask > 0 then
    print("[" .. SCRIPT .. "] Width cm now points at mask " .. input_seen(mask, "widthCm") .. ", projection " .. input_seen(projection, "widthCm") .. ", projection pin 2 " .. index_seen(projection, 2))
end
if #missed_proj > 0 then
    print("[" .. SCRIPT .. "] Projection did not accept: " .. table.concat(missed_proj, ", "))
end
if #missed_mask > 0 then
    print("[" .. SCRIPT .. "] Mask did not accept: " .. table.concat(missed_mask, ", "))
end
if #missed_height > 0 then
    print("[" .. SCRIPT .. "] Height did not accept: " .. table.concat(missed_height, ", "))
end
if #missed_variation > 0 then
    print("[" .. SCRIPT .. "] Variation did not accept: " .. table.concat(missed_variation, ", "))
end
print("[" .. SCRIPT .. "] Checks: " .. checks_note)
print("[" .. SCRIPT .. "] PatternProbe_Outputs has " .. tostring(output_count) .. " output pin(s): " .. output_pins)
print("[" .. SCRIPT .. "] One output means the mask stays a separate shader. Two outputs means this Octane build accepts both.")
if close_undo then
    local closer = close_undo
    close_undo = nil
    closer()
end
