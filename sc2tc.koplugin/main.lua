local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Archiver = require("ffi/archiver")
local logger = require("logger")

local PLUGIN_DIR = debug.getinfo(1, "S").source:match("^@(.*)/main%.lua$")

-- 轉換階段：依序套用。每階段載入存在的檔案（放在 dict/ 資料夾）
local PASSES = {
    { "STPhrases.txt", "STCharacters.txt" },                      -- 簡 → 繁
    { "TWPhrases.txt", "TWPhrasesIT.txt", "TWPhrasesName.txt", "TWPhrasesOther.txt" }, -- 台灣慣用詞
    { "TWVariants.txt" },                                         -- 台灣異體字
}

local function userfix_path()
    if PLUGIN_DIR then return PLUGIN_DIR .. "/sc2tc_userfix.txt" end
    local ok, DS = pcall(require, "datastorage")
    if ok and DS then return DS:getDataDir() .. "/sc2tc_userfix.txt" end
end

local function all_passes()
    local passes = { PASSES[1], PASSES[2], PASSES[3] }
    local up = userfix_path()
    if up then passes[4] = { up } end   -- 最後一輪：使用者自己的修正
    return passes
end

local CHAR_PAT = "[\1-\127\194-\244][\128-\191]*"   -- 任一 UTF-8 字元
local WIDE_PAT = "[\194-\244][\128-\191]*"              -- 只含非 ASCII 字元

local function load_pass(dir, files)
    local chars, dict, pmax, count = {}, {}, {}, 0
    for _, name in ipairs(files) do
        local path = name:sub(1, 1) == "/" and name or (dir .. "/dict/" .. name)
        local f = io.open(path, "r")
        if f then
            for line in f:lines() do
                local k, v = line:match("^([^\t]+)\t([^\t\r\n]+)")
                v = v and v:match("^%S+")
                if k and v then
                    count = count + 1
                    local len = select(2, k:gsub("[^\128-\191]", ""))
                    if len == 1 then
                        chars[k] = v
                    elseif len > 1 then
                        dict[k] = v
                        -- 以「前兩個字」為索引，記錄以它開頭的最長詞長
                        local pk = k:match("^" .. CHAR_PAT .. CHAR_PAT)
                        if len > (pmax[pk] or 0) then pmax[pk] = len end
                    end
                end
            end
            f:close()
        end
    end
    if count == 0 then return nil end

    -- 單字替換交給 C 實作的 gsub，速度最快
    local function char_pass(s)
        return (s:gsub(WIDE_PAT, chars))
    end
    if next(pmax) == nil then
        return function(text)
            if not text:find("[\128-\255]") then return text end
            return char_pass(text)
        end
    end

    return function(text)
        if not text:find("[\128-\255]") then return text end
        local starts, n = {}, 0
        for p in text:gmatch("()" .. CHAR_PAT) do
            n = n + 1
            starts[n] = p
        end
        starts[n + 1] = #text + 1
        local out, o = {}, 0
        local run_from, i = 1, 1
        while i < n do
            local lmax = pmax[text:sub(starts[i], starts[i + 2] - 1)]
            local hit = false
            if lmax then
                if lmax > n - i + 1 then lmax = n - i + 1 end
                for l = lmax, 2, -1 do
                    local r = dict[text:sub(starts[i], starts[i + l] - 1)]
                    if r then
                        if starts[i] > run_from then
                            o = o + 1
                            out[o] = char_pass(text:sub(run_from, starts[i] - 1))
                        end
                        o = o + 1
                        out[o] = r
                        i = i + l
                        run_from = starts[i]
                        hit = true
                        break
                    end
                end
            end
            if not hit then i = i + 1 end
        end
        if run_from <= #text then
            o = o + 1
            out[o] = char_pass(text:sub(run_from))
        end
        return table.concat(out)
    end
end

local function build_converter(dir)
    local fns = {}
    for idx, files in ipairs(all_passes()) do
        local fn = load_pass(dir, files)
        if fn then
            fns[#fns + 1] = fn
        elseif idx == 1 then
            return nil
        end
    end
    return function(text)
        for _, fn in ipairs(fns) do text = fn(text) end
        return text
    end
end

local function convert_markup(s, conv)
    s = s:gsub(">([^<]+)<", function(t) return ">" .. conv(t) .. "<" end)
    s = s:gsub("zh%-CN", "zh-TW"):gsub("zh%-SG", "zh-TW"):gsub("zh%-Hans", "zh-Hant")
    return s
end

local function is_text_entry(path)
    local p = path:lower()
    return p:match("%.x?html?$") or p:match("%.ncx$") or p:match("%.opf$")
end


-- 讀取並轉換全部內容（先放在記憶體，等使用者決定後才寫檔）
local function prepare(src, transform)
    local reader = Archiver.Reader:new()
    if not reader:open(src) then return nil, "無法開啟 EPUB" end
    local files = {}
    for entry in reader:iterate() do
        if entry.mode == "file" and entry.path ~= "mimetype" then
            local data = reader:extractToMemory(entry.path) or ""
            local item = { path = entry.path, data = data }
            if is_text_entry(entry.path) then
                item.data = transform(data)
                item.is_opf = entry.path:lower():match("%.opf$") ~= nil
            end
            files[#files + 1] = item
        end
    end
    reader:close()
    return files
end

local function is_compressed_media(path)
    local p = path:lower()
    return p:match("%.jpe?g$") or p:match("%.png$") or p:match("%.gif$") or p:match("%.webp$")
        or p:match("%.mp3$") or p:match("%.mp4$") or p:match("%.m4a$") or p:match("%.ogg$")
        or p:match("%.woff2?$")
end

local function write_epub(dst, files, add_suffix)
    local mtime = os.time()
    local writer = Archiver.Writer:new{}
    if not writer:open(dst, "epub") then return false, "無法建立輸出檔" end
    writer:setZipCompression("store")
    writer:addFileFromMemory("mimetype", "application/epub+zip", mtime)
    local mode = "store"
    for _, f in ipairs(files) do
        local want = is_compressed_media(f.path) and "store" or "deflate"
        if want ~= mode then
            writer:setZipCompression(want)
            mode = want
        end
        local data = f.data
        if add_suffix and f.is_opf then
            data = data:gsub("(<dc:title[^>]*>)([^<]*)(</dc:title>)", "%1%2（繁）%3", 1)
        end
        writer:addFileFromMemory(f.path, data, mtime)
    end
    writer:close()
    return true
end

-- 要從簡體版複製到繁體版的設定（字型、字級、邊距、行距、字距、樣式微調等）
local function want_key(k)
    if type(k) ~= "string" then return false end
    return k:match("^copt_") ~= nil or k:match("^font_") ~= nil
        or k:match("^style_tweaks") ~= nil
        or k == "css" or k == "line_spacing" or k == "gamma" or k == "fallback_font"
end

local function replace_plain(s, old, new)
    local out, pos, cnt = {}, 1, 0
    while true do
        local a, b = s:find(old, pos, true)
        if not a then break end
        out[#out + 1] = s:sub(pos, a - 1)
        out[#out + 1] = new
        pos = b + 1
        cnt = cnt + 1
    end
    if cnt == 0 then return s, 0 end
    out[#out + 1] = s:sub(pos)
    return table.concat(out), cnt
end

local function ulen(s) return select(2, s:gsub("[^\128-\191]", "")) end

local function uchars(s)
    local t = {}
    for ch in s:gmatch("[\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    return t
end

-- 從「原文 → 修改後」找出實際變動的片段；若只有 1 個字，就帶上相鄰的字（至少 2 個字）。
-- 回傳 錯誤寫法, 正確寫法
local function minimal_fix(old, new)
    local a, b = uchars(old), uchars(new)
    local p = 0
    while p < #a and p < #b and a[p + 1] == b[p + 1] do p = p + 1 end
    local q = 0
    while q < #a - p and q < #b - p and a[#a - q] == b[#b - q] do q = q + 1 end
    local l, r = p + 1, #a - q
    local delta = #b - #a
    while true do
        if (r - l + 1) >= 2 and ((r + delta) - l + 1) >= 2 then break end
        if l > 1 then
            l = l - 1
        elseif r < #a then
            r = r + 1
        else
            break
        end
    end
    return table.concat(a, "", l, r), table.concat(b, "", l, r + delta)
end

local function check_fix(old, new)
    if new == old then return "文字沒有變更。" end
    if ulen(old) < 2 or ulen(new) < 2 then
        return "請連同前後文一起選取、修改，至少 2 個字（單字會誤改整本書）。"
    end
    if old:find("%s") or new:find("%s") or old:find("[<>&]") or new:find("[<>&]") then
        return "文字不能包含空白、換行或 < > & 符號。"
    end
end

local function append_userfix(old, new)
    local path = userfix_path()
    if not path then return false end
    local f = io.open(path, "a")
    if not f then return false end
    f:write(old, "\t", new, "\n")
    f:close()
    return true
end

local Sc2tc = WidgetContainer:extend{ name = "sc2tc", is_doc_only = false }

local function supported_ext(src)
    local ext = src and src:lower():match("%.(%w+)$")
    if ext == "epub" then return ext end
end

function Sc2tc:init()
    self.ui.menu:registerToMainMenu(self)
    if self.ui.highlight and supported_ext(self.ui.document and self.ui.document.file) then
        -- 只在 EPUB 裡，選取文字後的選單才多一個「修正繁體字」
        self.ui.highlight:addToHighlightDialog("12_sc2tc", function(this)
            return {
                text = "修正繁體字",
                callback = function()
                    local txt = this.selected_text and this.selected_text.text
                    this:onClose()
                    if txt and txt ~= "" then self:showFixDialog(txt) end
                end,
            }
        end)
    end
end

function Sc2tc:pendingCount()
    local p = self.ui.doc_settings and self.ui.doc_settings:readSetting("sc2tc_pending")
    return p and #p or 0
end

function Sc2tc:addToMainMenu(menu_items)
    menu_items.sc2tc = {
        text = "簡轉繁 (EPUB)",
        sorting_hint = "more_tools",
        sub_item_table = {
            {
                text = "轉換本書（簡→繁）",
                callback = function() self:run() end,
            },
            {
                text_func = function() return "套用待修正項目 (" .. self:pendingCount() .. ")" end,
                enabled_func = function() return self:pendingCount() > 0 end,
                callback = function() self:applyPending() end,
            },
        },
    }
end

local function fail(text, prefix)
    UIManager:show(InfoMessage:new{ text = (prefix or "轉換失敗：") .. tostring(text) })
end

function Sc2tc:copySettings(dst)
    local ok, err = pcall(function()
        local DocSettings = require("docsettings")
        local src_data = self.ui.doc_settings and self.ui.doc_settings.data
        if not src_data then
            src_data = DocSettings:open(self.ui.document.file).data
        end
        local ds = DocSettings:open(dst)
        for k, v in pairs(src_data) do
            if want_key(k) then ds:saveSetting(k, v) end
        end
        ds:flush()
    end)
    if not ok then logger.warn("sc2tc: copy settings failed:", err) end
    return ok
end

-- 關閉目前的書，用 tmp 覆蓋原檔，再重新開啟
function Sc2tc:swapIn(src, tmp, notice)
    local ReaderUI = require("apps/reader/readerui")
    self.ui:onClose()
    local rok = os.rename(tmp, src)
    if not rok then os.remove(tmp) end
    ReaderUI:showReader(src)
    local text = (not rok) and "取代原檔失敗，已保留原來的版本。" or notice
    if text then UIManager:show(InfoMessage:new{ text = text }) end
end

---------------------------------------------------------------------------
-- 修正轉錯的字
---------------------------------------------------------------------------
function Sc2tc:showFixDialog(old)
    local InputDialog = require("ui/widget/inputdialog")
    local dlg
    dlg = InputDialog:new{
        title = "修正繁體字",
        input = old,
        description = "只要把錯的字改對即可。程式會找出你改動的部分，修正整本書中所有相同的寫法，之後轉換新書也會套用。",
        buttons = {{
            {
                text = "取消",
                id = "close",
                callback = function() UIManager:close(dlg) end,
            },
            {
                text = "稍後套用",
                callback = function()
                    local new = dlg:getInputText()
                    UIManager:close(dlg)
                    self:saveFix(old, new, false)
                end,
            },
            {
                text = "現在套用",
                is_enter_default = true,
                callback = function()
                    local new = dlg:getInputText()
                    UIManager:close(dlg)
                    self:saveFix(old, new, true)
                end,
            },
        }},
    }
    UIManager:show(dlg)
    dlg:onShowKeyboard()
end

function Sc2tc:saveFix(old, new, apply_now)
    local err = check_fix(old, new)
    if err then
        UIManager:show(InfoMessage:new{ text = err })
        return
    end
    old, new = minimal_fix(old, new)   -- 只取真正改動的部分，才能套用到全書
    append_userfix(old, new)           -- 立即存進使用者修正字典
    local ds = self.ui.doc_settings
    local pending = ds and ds:readSetting("sc2tc_pending") or {}
    pending[#pending + 1] = { old, new }
    if ds then
        ds:saveSetting("sc2tc_pending", pending)
        pcall(function() ds:flush() end)   -- 立即寫入磁碟，避免當機或斷電時遺失待套用清單
    end
    if apply_now then
        self:applyPending(pending)
    else
        UIManager:show(InfoMessage:new{
            text = "已儲存修正：「" .. old .. "」→「" .. new .. "」\n（共 " .. #pending .. " 項待套用）。之後可從選單「套用待修正項目」一次修正整本書。",
            timeout = 4,
        })
    end
end

function Sc2tc:applyPending(pending_override)
    local src = self.ui.document and self.ui.document.file
    local ext = supported_ext(src)
    local ds = self.ui.doc_settings
    local pending = pending_override or (ds and ds:readSetting("sc2tc_pending"))
    if not ext or not pending or #pending == 0 then
        UIManager:show(InfoMessage:new{ text = "沒有待套用的修正。" })
        return
    end
    local n = #pending
    local msg = InfoMessage:new{ text = "套用修正中，請稍候…" }
    UIManager:show(msg)
    UIManager:scheduleIn(0.3, function()
        local total = 0
        local function transform(t)
            for _, fx in ipairs(pending) do
                local c
                t, c = replace_plain(t, fx[1], fx[2])
                total = total + c
            end
            return t
        end
        local tmp = src:match("^(.*)%.%w+$") .. ".tc.tmp"
        local ok, res, err = pcall(function()
            local files, e = prepare(src, transform)
            if not files then return false, e end
            if total == 0 then
                return false, "在書中找不到要修正的文字（可能跨越了標籤，或已經修正過）。"
            end
            return write_epub(tmp, files, false)
        end)
        UIManager:close(msg)
        if not ok then
            logger.err("sc2tc:", res)
            os.remove(tmp)
            return fail(res, "修正失敗：")
        end
        if not res then
            os.remove(tmp)
            return fail(err, "修正失敗：")
        end
        if ds then ds:delSetting("sc2tc_pending") end
        self:swapIn(src, tmp, "已修正整本書共 " .. total .. " 處（" .. n .. " 項修正）。")
    end)
end

---------------------------------------------------------------------------
-- 簡轉繁
---------------------------------------------------------------------------
function Sc2tc:run()
    local src = self.ui.document and self.ui.document.file
    local ext = supported_ext(src)
    if not ext then
        UIManager:show(InfoMessage:new{ text = "請先在閱讀器中開啟一本 EPUB。" })
        return
    end
    local dir = self.path or PLUGIN_DIR
    local msg = InfoMessage:new{ text = "轉換中，請稍候…（大書可能需要幾十秒）" }
    UIManager:show(msg)
    UIManager:scheduleIn(0.3, function()
        local ok, job, err = pcall(function()
            local conv = build_converter(dir)
            if not conv then
                return nil, "找不到字典檔，請把 STCharacters.txt 等放進外掛的 dict/ 資料夾"
            end
            local files, e = prepare(src, function(t) return convert_markup(t, conv) end)
            if not files then return nil, e end
            return { write = function(dst, suffix) return write_epub(dst, files, suffix) end }
        end)
        UIManager:close(msg)
        if not ok then
            logger.err("sc2tc:", job)
            return fail(job)
        end
        if not job then return fail(err) end
        self:askReplace(src, job)
    end)
end

function Sc2tc:askReplace(src, job)
    UIManager:show(ConfirmBox:new{
        text = "轉換完成。\n要刪除原來的簡體版嗎？\n\n"
            .. "【刪除並取代】繁體版會取代原檔，並沿用原有的閱讀設定（簡體版無法復原）。\n"
            .. "【保留簡體版】另存為「書名.tc.副檔名」，並複製目前的版面設定。",
        ok_text = "刪除並取代",
        cancel_text = "保留簡體版",
        ok_callback = function() self:finish(src, job, true) end,
        cancel_callback = function() self:finish(src, job, false) end,
    })
end

function Sc2tc:finish(src, job, replace)
    local msg = InfoMessage:new{ text = "寫入中…" }
    UIManager:show(msg)
    UIManager:scheduleIn(0.3, function()
        local ReaderUI = require("apps/reader/readerui")
        local base, ext = src:match("^(.*)%.(%w+)$")
        local dst = replace and (base .. ".tc.tmp") or (base .. ".tc." .. ext)
        local ok, res, err = pcall(job.write, dst, not replace)
        UIManager:close(msg)
        if not ok then
            logger.err("sc2tc:", res)
            return fail(res)
        end
        if not res then
            os.remove(dst)
            return fail(err)
        end

        if replace then
            self:swapIn(src, dst, nil)
        else
            self:copySettings(dst)
            UIManager:show(ConfirmBox:new{
                text = "完成：\n" .. dst .. "\n要現在開啟嗎？",
                ok_text = "開啟",
                ok_callback = function()
                    if self.ui.switchDocument then
                        self.ui:switchDocument(dst)
                    else
                        self.ui:onClose()
                        ReaderUI:showReader(dst)
                    end
                end,
            })
        end
    end)
end

return Sc2tc
