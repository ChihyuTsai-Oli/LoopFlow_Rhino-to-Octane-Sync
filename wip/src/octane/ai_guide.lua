-- 給 AI 的說明。lua 資料夾裡每支腳本開頭的判斷會載入這個檔；放在上一層，不會出現在 Octane 的腳本選單。
-- 呼叫：loadfile(這個檔)(lua 資料夾, 腳本檔名, 會不會開視窗)
-- arg[1] 為 "guide" 時印使用說明：arg[2] 是主題 overview／commands，再加 "en" 為英文。
local folder, script, opens_windows = ...
local TOPICS = { overview = "USER_GUIDE", commands = "COMMANDS" }
local PACKAGE = "loopflow-rhino-to-octanerender-sync"
local SITE = "https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync"

local function read(path)
    local file = path and io.open(path, "rb")
    if not file then
        return nil
    end
    local text = file:read("a")
    file:close()
    return (text:gsub("^\239\187\191", ""))
end

-- 使用說明留在 Rhino 套件裡，不拷到「文件」
local function help_folder()
    local root = (os.getenv("APPDATA") or "") .. "\\McNeel\\Rhinoceros\\packages\\"
    for _, rhino in ipairs({ "9.0", "8.0" }) do
        local package = root .. rhino .. "\\" .. PACKAGE .. "\\"
        local version = read(package .. "manifest.txt")
        if version then
            return package .. version:match("^%s*(.-)%s*$") .. "\\templates\\help\\"
        end
    end
end

local asked = type(arg) == "table" and arg[1] == "guide"
local topic = asked and TOPICS[arg[2]] and arg[2] or nil
local english = asked and (arg[2] == "en" or arg[3] == "en")

local text
if topic then
    local help = help_folder()
    text = help and read(help .. TOPICS[topic] .. (english and ".md" or "_zh-TW.md"))
else
    text = read(folder .. "..\\" .. (english and "AI_GUIDE.md" or "AI_GUIDE_TW.md"))
end
print(text or ("Guide not found. Read it on the website: " .. SITE))

if asked then
    return
end
print("\n[LoopFlow R2O] " .. script .. " was not run and nothing was changed. An AI started it through MCP.")
if opens_windows then
    print("This script opens windows that an AI cannot answer. Ask the user to run it from Octane's Script menu.")
else
    print('Read the guide above first. Then run the script again with the arguments {"quiet"}.')
end
print('More help: run any script in this folder with {"guide", "overview"} or {"guide", "commands"}. Add "en" for English.')
