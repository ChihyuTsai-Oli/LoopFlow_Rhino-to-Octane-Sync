-- Batch Connect: connect each selected source to the matching input pin on same-type targets.
-- The most common selected node type is the target set. On a tie, use the type that can receive the others.
-- A source with one compatible pin can connect even when it has no existing link.
-- A source that can enter several pins stops when it has no same-type parent.
-- One or more same-type parents run when they all use the same pin. Different pins stop the batch.
-- Success writes a log only. A failed check does not change the scene. A failure mid-apply is not undone.
-- Docs: wip/docs workflow document
--
-- @description Batch Connect
-- @shortcut Shift+C

-- AI 經 MCP 執行時只交出操作說明，不執行；人從選單或熱鍵執行不受影響。每支腳本同一段，測試會核對。
do
    local SCRIPT_FILE, OPENS_WINDOWS = "BatchConnect.lua", true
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

local SCRIPT = "Batch Connect"

local function node_props(node)
    if not node or not node.getProperties then
        return nil
    end
    local ok, props = pcall(function()
        return node:getProperties()
    end)
    if ok and type(props) == "table" then
        return props
    end
    return nil
end

local function same_node(a, b)
    if not a or not b then
        return false
    end
    if a == b then
        return true
    end
    local pa, pb = node_props(a), node_props(b)
    if not pa or not pb then
        return false
    end
    if pa.type ~= pb.type or pa.isNode ~= pb.isNode or pa.isGraph ~= pb.isGraph then
        return false
    end
    if type(pa.name) ~= "string" or pa.name == "" or pa.name ~= pb.name then
        return false
    end
    local apos, bpos = pa.position, pb.position
    if type(apos) == "table" and type(bpos) == "table" then
        return apos[1] == bpos[1] and apos[2] == bpos[2]
    end
    return true
end

local function node_label(node)
    local props = node_props(node) or {}
    if type(props.name) == "string" and props.name ~= "" then
        return props.name
    end
    return "unnamed node"
end

local function node_type(node)
    local props = node_props(node)
    if not props then
        return nil
    end
    return props.type
end

local function is_input_info(info)
    if type(info) ~= "table" then
        return false
    end
    if info.isOutput == true or info.isOut == true or info.isInput == false then
        return false
    end
    local name = type(info.name) == "string" and info.name:lower() or ""
    if name == "output" or name == "out" then
        return false
    end
    return info.id ~= nil
end

local function pin_list(node)
    local ok, count = pcall(function()
        return node:getPinCount()
    end)
    if not ok or type(count) ~= "number" then
        return nil
    end
    local pins = {}
    for ix = 1, count do
        local ok_info, info = pcall(function()
            return node:getPinInfoIx(ix)
        end)
        if ok_info and is_input_info(info) then
            pins[#pins + 1] = {
                ix = ix,
                id = info.id,
                name = (type(info.name) == "string" and info.name ~= "") and info.name or tostring(info.id),
            }
        end
    end
    return pins
end

local function can_connect(target, pin, source)
    if target.canConnectToIx then
        local ok, can = pcall(function()
            return target:canConnectToIx(pin.ix, source)
        end)
        if ok and type(can) == "boolean" then
            return can
        end
    end
    if target.canConnectTo then
        local ok, can = pcall(function()
            return target:canConnectTo(pin.id, source)
        end)
        if ok and type(can) == "boolean" then
            return can
        end
    end
    return nil
end

local function connected_node(target, pin)
    if target.getInputNode then
        local ok, linked = pcall(function()
            return target:getInputNode(pin.id)
        end)
        if ok then
            return linked
        end
    end
    if target.getConnectedNodeIx then
        local ok, linked = pcall(function()
            return target:getConnectedNodeIx(pin.ix)
        end)
        if ok then
            return linked
        end
    end
    if target.getConnectedNode then
        local ok, linked = pcall(function()
            return target:getConnectedNode(pin.id)
        end)
        if ok then
            return linked
        end
    end
    return nil, "fail"
end

local function pin_by_id(node, pin_id)
    local pins = pin_list(node)
    if not pins then
        return nil, nil
    end
    for _, pin in ipairs(pins) do
        if pin.id == pin_id then
            return pin, pins
        end
    end
    return nil, pins
end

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

local function fail(text)
    message_box(text)
    return nil, text
end

local function collect_selection()
    if not octane or not octane.project or not octane.project.getSelection then
        return nil, "The Octane selection API is not available. Stopped. The scene was not changed."
    end
    local ok, selected = pcall(function()
        return octane.project.getSelection()
    end)
    if not ok or type(selected) ~= "table" then
        return nil, "Could not read the selection. Stopped. The scene was not changed."
    end
    local nodes = {}
    local function add(node)
        local props = node_props(node)
        if not props or props.isNode ~= true or node_type(node) == nil then
            return
        end
        for _, have in ipairs(nodes) do
            if same_node(have, node) then
                return
            end
        end
        nodes[#nodes + 1] = node
    end
    for _, item in ipairs(selected) do
        add(item)
    end
    if #nodes == 0 then
        return nil, "No nodes are selected. Stopped. The scene was not changed."
    end
    return nodes
end

local function selection_graph(nodes)
    local graph
    for _, node in ipairs(nodes) do
        local props = node_props(node)
        local owner = props and props.graphOwner
        if not owner then
            return nil, "Could not tell which Node Graph these nodes belong to. Stopped. The scene was not changed."
        end
        if not graph then
            graph = owner
        elseif not same_node(graph, owner) then
            return nil, "The selection spans more than one Node Graph. Stopped. The scene was not changed."
        end
    end
    return graph
end

local function receives_any(sample, others)
    local pins = pin_list(sample)
    if not pins then
        return nil
    end
    for _, other in ipairs(others) do
        for _, pin in ipairs(pins) do
            local can = can_connect(sample, pin, other)
            if can == nil then
                return nil
            end
            if can then
                return true
            end
        end
    end
    return false
end

local function choose_targets(nodes)
    local groups = {}
    for _, node in ipairs(nodes) do
        local kind = node_type(node)
        local group
        for _, have in ipairs(groups) do
            if have.type == kind then
                group = have
                break
            end
        end
        if not group then
            group = { type = kind, nodes = {} }
            groups[#groups + 1] = group
        end
        group.nodes[#group.nodes + 1] = node
    end

    local max_count = 0
    for _, group in ipairs(groups) do
        if #group.nodes > max_count then
            max_count = #group.nodes
        end
    end
    local leaders = {}
    for _, group in ipairs(groups) do
        if #group.nodes == max_count then
            leaders[#leaders + 1] = group
        end
    end

    local target_group = leaders[1]
    if #leaders ~= 1 then
        local candidates = {}
        for _, group in ipairs(leaders) do
            local others = {}
            for _, node in ipairs(nodes) do
                if node_type(node) ~= group.type then
                    others[#others + 1] = node
                end
            end
            local can = receives_any(group.nodes[1], others)
            if can == nil then
                return nil, nil, "Could not tell whether the pin accepts this node. Stopped. The scene was not changed."
            end
            if can then
                candidates[#candidates + 1] = group
            end
        end
        if #candidates ~= 1 then
            return nil, nil, "Could not tell sources from targets. Stopped. The scene was not changed."
        end
        target_group = candidates[1]
    end

    local sources = {}
    for _, node in ipairs(nodes) do
        if node_type(node) ~= target_group.type then
            sources[#sources + 1] = node
        end
    end
    if #sources == 0 or #target_group.nodes == 0 then
        return nil, nil, "Could not tell sources from targets. Stopped. The scene was not changed."
    end
    return target_group.nodes, sources
end

local function compatible_pins(target, source)
    local pins = pin_list(target)
    if not pins then
        return nil, "Could not read pins. Stopped. The scene was not changed."
    end
    local matched = {}
    for _, pin in ipairs(pins) do
        local can = can_connect(target, pin, source)
        if can == nil then
            return nil, "Could not tell whether the pin accepts this node. Stopped. The scene was not changed."
        end
        if can then
            matched[#matched + 1] = pin
        end
    end
    return matched
end

local function nodes_of_type(graph, node_type_id, extra)
    local list = {}
    local function add(node)
        if node_type(node) ~= node_type_id then
            return
        end
        for _, have in ipairs(list) do
            if same_node(have, node) then
                return
            end
        end
        list[#list + 1] = node
    end
    if graph and graph.findNodes then
        local ok, found = pcall(function()
            return graph:findNodes(node_type_id, false)
        end)
        if not ok or type(found) ~= "table" then
            ok, found = pcall(function()
                return graph:findNodes(node_type_id)
            end)
        end
        if ok and type(found) == "table" then
            for _, node in ipairs(found) do
                add(node)
            end
        end
    end
    for _, node in ipairs(extra or {}) do
        add(node)
    end
    return list
end

local function parents_using_source(graph, target_type_id, targets, source)
    local parents = {}
    local function find_parent(node)
        for _, parent in ipairs(parents) do
            if same_node(parent.node, node) then
                return parent
            end
        end
        return nil
    end
    for _, node in ipairs(nodes_of_type(graph, target_type_id, targets)) do
        local pins = pin_list(node)
        if not pins then
            return nil, "Could not read pins. Stopped. The scene was not changed."
        end
        for _, pin in ipairs(pins) do
            local linked, err = connected_node(node, pin)
            if err == "fail" then
                return nil, "Could not read the existing connection. Stopped. The scene was not changed."
            end
            if linked and same_node(linked, source) then
                local parent = find_parent(node)
                if not parent then
                    parent = { node = node, pins = {} }
                    parents[#parents + 1] = parent
                end
                local seen = false
                for _, have in ipairs(parent.pins) do
                    if have.id == pin.id then
                        seen = true
                        break
                    end
                end
                if not seen then
                    parent.pins[#parent.pins + 1] = pin
                end
            end
        end
    end
    return parents
end

local function same_pin_ids(a, b)
    if #a ~= #b then
        return false
    end
    for _, pin in ipairs(a) do
        local found = false
        for _, other in ipairs(b) do
            if other.id == pin.id then
                found = true
                break
            end
        end
        if not found then
            return false
        end
    end
    return true
end

local function resolve_sources(graph, targets, sources)
    local resolved = {}
    local template = targets[1]
    local target_type_id = node_type(template)
    for _, source in ipairs(sources) do
        local matched, err = compatible_pins(template, source)
        if not matched then
            return nil, err
        end
        local pins
        if #matched == 1 then
            pins = matched
        else
            local parents, parent_err = parents_using_source(graph, target_type_id, targets, source)
            if not parents then
                return nil, parent_err
            end
            local label = node_label(source)
            if #parents == 0 then
                if #matched > 1 then
                    return nil, '"' .. label .. '" can connect to more than one pin and has no parent of the target type. Stopped. The scene was not changed.'
                end
                return nil, '"' .. label .. '" cannot connect to these targets. Stopped. The scene was not changed.'
            end
            pins = parents[1].pins
            for index = 2, #parents do
                if not same_pin_ids(pins, parents[index].pins) then
                    return nil, '"' .. label .. '" is connected to same-type parents on different pins. Stopped. The scene was not changed.'
                end
            end
            if #pins == 0 then
                return nil, '"' .. label .. '" has no identifiable pin. Stopped. The scene was not changed.'
            end
        end
        resolved[#resolved + 1] = { node = source, pins = pins }
    end
    return resolved
end

local function depends_on(node, goal, depth, stack)
    if depth > 48 then
        return true
    end
    for _, seen in ipairs(stack) do
        if same_node(seen, node) then
            return false
        end
    end
    stack[#stack + 1] = node
    local pins = pin_list(node)
    if pins then
        for _, pin in ipairs(pins) do
            local linked = connected_node(node, pin)
            if linked then
                if same_node(linked, goal) or depends_on(linked, goal, depth + 1, stack) then
                    return true
                end
            end
        end
    end
    stack[#stack] = nil
    return false
end

local function build_plan(targets, resolved)
    local owner = {}
    local actions = {}
    local skipped = 0
    for _, source in ipairs(resolved) do
        for _, pin in ipairs(source.pins) do
            local previous = owner[pin.id]
            if previous and not same_node(previous, source.node) then
                return nil, nil, "Two sources would write the same pin. Stopped. The scene was not changed."
            end
            owner[pin.id] = source.node
        end
        for _, target in ipairs(targets) do
            if same_node(target, source.node) then
                return nil, nil, "A source and a target are the same node. Stopped. The scene was not changed."
            end
            for _, wanted in ipairs(source.pins) do
                local pin, pins = pin_by_id(target, wanted.id)
                if not pin then
                    return nil, nil, '"' .. node_label(target) .. '" has no matching pin. Stopped. The scene was not changed.'
                end
                if not pins then
                    return nil, nil, "Could not read pins. Stopped. The scene was not changed."
                end
                local can = can_connect(target, pin, source.node)
                if can == nil then
                    return nil, nil, "Could not tell whether the pin accepts this node. Stopped. The scene was not changed."
                end
                if not can then
                    return nil, nil, '"' .. node_label(source.node) .. '" cannot connect to "' .. node_label(target) .. '". Stopped. The scene was not changed.'
                end
                local linked, err = connected_node(target, pin)
                if err == "fail" then
                    return nil, nil, "Could not read the existing connection. Stopped. The scene was not changed."
                end
                if linked and same_node(linked, source.node) then
                    skipped = skipped + 1
                else
                    if depends_on(source.node, target, 0, {}) then
                        return nil, nil, "This connection would create a cycle. Stopped. The scene was not changed."
                    end
                    actions[#actions + 1] = {
                        target = target,
                        pin = pin,
                        source = source.node,
                    }
                end
            end
        end
    end
    return actions, skipped
end

local function connect_pin(target, pin, source)
    local ok = pcall(function()
        if target.connectToIx then
            target:connectToIx(pin.ix, source)
            return
        end
        target:connectTo(pin.id, source)
    end)
    if not ok then
        return false
    end
    local linked = connected_node(target, pin)
    return linked and same_node(linked, source)
end

local function apply_plan(graph, actions)
    local done = 0
    for _, action in ipairs(actions) do
        if not connect_pin(action.target, action.pin, action.source) then
            return done, "Stopped during apply. Completed " .. tostring(done) .. ". Nothing was undone."
        end
        done = done + 1
    end
    if graph and graph.evaluate then
        pcall(function()
            graph:evaluate()
        end)
    end
    return done
end

local function main()
    local nodes, sel_err = collect_selection()
    if not nodes then
        return fail(sel_err)
    end
    local graph, graph_err = selection_graph(nodes)
    if not graph then
        return fail(graph_err)
    end
    local targets, sources, choose_err = choose_targets(nodes)
    if not targets then
        return fail(choose_err)
    end
    local resolved, resolve_err = resolve_sources(graph, targets, sources)
    if not resolved then
        return fail(resolve_err)
    end
    local actions, skipped, plan_err = build_plan(targets, resolved)
    if not actions then
        return fail(plan_err)
    end
    local done, apply_err = apply_plan(graph, actions)
    if apply_err then
        return fail(apply_err)
    end
    print("[" .. SCRIPT .. "] Connected " .. tostring(done) .. ". Skipped " .. tostring(skipped) .. ".")
end

main()
