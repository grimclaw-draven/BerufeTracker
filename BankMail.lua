-- Bank and mailbox: "what you need"
-- * Bank open: list of materials the logged-in character needs for their own professions that are in
--   their bank (minus bags); button "Alles Benötigte entnehmen" moves exactly these amounts into the bags.
-- * Mailbox open: what other own characters (same faction) need for their professions and the logged-in
--   character has to spare (stock minus own demand); a click attaches it and fills in the recipient.
-- Demand per character: BT.CharNeed (own professions/skills, active guide, own stock).
local _, BT = ...
local L = BT.L

local PANEL_WIDTH, ROW_HEIGHT, MAX_ROWS = 260, 18, 18
local STEP_DELAY = 0.25 -- seconds between two item moves (items are briefly locked)
local MAX_TRIES = 12 -- how often to wait for a locked slot before skipping it

local function Opt() return BT.db and BT.db.opt or {} end
-- off by default; enable in the Settings tab (opt.stockHelper)
function BT.StockHelperOn() return Opt().stockHelper == true end

-- Is the mailbox really open? Do not only track the MAIL_SHOW event: if MAIL_CLOSED does not arrive (e.g. when
-- walking away), the mail window would otherwise later appear at the bank.
local function MailIsOpen()
    if not BT.mailOpen then return false end
    if MailFrame and MailFrame.IsShown then return MailFrame:IsShown() and true or false end
    return true
end

local function Prefix(text) print("|cffffcc00BerufeTracker:|r " .. text) end

-- Name for the recipient field: Forever keys are "First Last", mail is sent to the first name.
function BT.MailName(id) return (id:match("^(%S+)")) or id end
-- Send mail right after attaching? (setting, off by default)
function BT.MailAutoSendOn() return BT.db and BT.db.opt and BT.db.opt.mailAutoSend == true or false end
-- Recipient for mail: in WoW Forever the full name including surname (like the character key).
function BT.MailRecipient(id) return id end

local function Sorted(list)
    table.sort(list, function(a, b)
        if a.who ~= b.who then return (a.who or "") < (b.who or "") end
        return BT.Before(BT.ItemName(a.key), BT.ItemName(b.key))
    end)
    return list
end

-- What a character needs themselves: base materials and intermediates they do not craft themselves.
-- Self-crafted intermediates count via their raw materials (otherwise double).
-- Intermediates the recipient crafts himself only count through their raw materials; but if he lacks the profession
-- that makes it (e.g. bars need Mining for smelting), the finished item itself is wanted.
local function CanCraft(id, key)
    if not BT.CraftTemplateFor then return true end
    local _, prof = BT.CraftTemplateFor(nil, nil, key)
    if not prof then return true end
    local rec = BT.db and BT.db.chars[id]
    return (rec and rec.skills and rec.skills[prof] or 0) > 0
end

local function Wanted(res, key, id)
    if res.need <= 0 then return false end
    if not (BT.RECIPES[key] and res.crafts > 0) then return true end
    return id ~= nil and not CanCraft(id, key)
end

-- What the other characters (same faction, no guild bank, not hidden) still need: { {id, result} }
local function Others()
    local list = {}
    for _, id in ipairs(BT.CharIds()) do
        if id ~= BT.me and not BT.IsGuild(id) and not BT.IsIgnored(id) and BT.SameFaction(id) then
            list[#list + 1] = { id = id, result = BT.CharNeed(id) }
        end
    end
    return list
end

-- Stock of the logged-in character, split into own demand and what goes to the other characters.
-- Spare = bags + mail + bank minus own demand; of that, the others get what they still miss. Items in the bags
-- count for the others first: what was already taken out for them stays theirs (previously the own demand,
-- covered from the bags first, swallowed it and the bank kept offering the same amount again).
-- fromBank = own demand still in the bank; spareBags/spareBank = for the others, in the bags / still in the bank.
local function MyStock()
    local me = BT.me
    local rec = me and BT.db and BT.db.chars[me]
    if not rec then return nil end
    local mine = BT.CharNeed(me)
    local others = Others()
    local want = {}
    for _, other in ipairs(others) do
        for key, res in pairs(other.result) do
            if res.missing > 0 and Wanted(res, key, other.id) then want[key] = (want[key] or 0) + res.missing end
        end
    end
    local bags, bank, mail = rec.bags or {}, rec.bank or {}, (BT.Source(me, "mail") or {})
    local fromBank, spareBags, spareBank = {}, {}, {}
    local keys = {}
    for key in pairs(bags) do keys[key] = true end
    for key in pairs(bank) do keys[key] = true end
    for key in pairs(keys) do
        local inBags, inBank, inMail = bags[key] or 0, bank[key] or 0, mail[key] or 0
        local own = mine[key] and mine[key].need or 0
        local forOthers = math.min(want[key] or 0, math.max(0, inBags + inBank + inMail - own))
        local othersInBags = math.min(inBags, forOthers)
        local left = math.max(0, own - (inBags - othersInBags) - inMail)
        local useBank = math.min(inBank, left)
        fromBank[key] = useBank
        spareBags[key] = othersInBags
        spareBank[key] = math.min(inBank - useBank, forOthers - othersInBags)
    end
    return { need = mine, bags = bags, fromBank = fromBank, spareBags = spareBags, spareBank = spareBank, others = others }
end

-- Bank: amount per material the logged-in character should take from the bank for their own professions.
function BT.BankWithdrawList()
    local stock, list = MyStock(), {}
    if not stock then return list end
    for key, take in pairs(stock.fromBank) do
        if take > 0 then
            list[#list + 1] = { key = key, count = take, bags = stock.bags[key] or 0, need = stock.need[key].need }
        end
    end
    return Sorted(list)
end

-- What other characters (same faction, no guild bank, not hidden) still need and the logged-in one
-- has to spare: count = can be mailed from the bags right away, bank = spare in the bank (withdraw there).
function BT.MailSuggestions()
    local stock, list = MyStock(), {}
    if not stock then return list end
    local bags, bank = {}, {}
    for key, n in pairs(stock.spareBags) do bags[key] = n end
    for key, n in pairs(stock.spareBank) do bank[key] = n end
    for _, other in ipairs(stock.others) do
        local id = other.id
        for key, res in pairs(other.result) do
            local inBags, inBank = bags[key] or 0, bank[key] or 0
            if res.missing > 0 and Wanted(res, key, id) and inBags + inBank > 0 then
                local send = math.min(res.missing, inBags)
                local later = math.min(res.missing - send, inBank)
                bags[key], bank[key] = inBags - send, inBank - later
                list[#list + 1] = { who = id, key = key, count = send, bank = later, missing = res.missing }
            end
        end
    end
    return Sorted(list)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Moving items: one move per tick, wait for locked slots.
---@class BTStockMove
---@field reserved table<string, boolean>
---@field moved number
---@field doneText string?
---@field onDone function?
---@field token table
local queue = {}
---@type BTStockMove?
local running = nil

local function ItemKey(info)
    if not info then return nil end
    local id, link = info.itemID, info.hyperlink
    if (issecretvalue and (issecretvalue(id) or issecretvalue(link))) then return nil end
    return BT.ItemKeyFromLink(id, link)
end

local function FreeBagSlot(reserved)
    for _, bag in ipairs(BT.BagContainers()) do
        local family = 0
        if C_Container.GetContainerNumFreeSlots then
            local _, kind = C_Container.GetContainerNumFreeSlots(bag)
            family = kind or 0
        end
        if family == 0 then
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                if not reserved[bag .. ":" .. slot] and not C_Container.GetContainerItemInfo(bag, slot) then
                    return bag, slot
                end
            end
        end
    end
end

-- Largest stack of an item (nil if unknown)
local function MaxStack(itemID)
    if not itemID then return nil end
    local size
    if C_Item and C_Item.GetItemMaxStackSizeByID then
        size = C_Item.GetItemMaxStackSizeByID(itemID)
    elseif GetItemInfo then
        size = select(8, GetItemInfo(itemID))
    end
    if type(size) ~= "number" or (issecretvalue and issecretvalue(size)) then return nil end
    return size
end

-- Bag slot with a stack of the same material that still has room: fill it up before opening a new stack.
local function PartialStack(key, maxStack)
    if not maxStack or maxStack <= 1 then return nil end
    for _, bag in ipairs(BT.BagContainers()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local count = info and tonumber(info.stackCount)
            if info and count and count < maxStack and ItemKey(info) == key then
                return bag, slot, maxStack - count, info.isLocked
            end
        end
    end
end

local function FreeMailSlot()
    for index = 1, ATTACHMENTS_MAX_SEND or 12 do
        if not GetSendMailItem(index) then return index end
    end
end

-- Next slot with the material in the containers; nil if there is none left.
local function FindItem(containers, key, skip)
    for _, bag in ipairs(containers) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not skip[bag .. ":" .. slot] and ItemKey(info) == key then return bag, slot, info end
        end
    end
end

-- completed = everything done (or attachments full): then onDone, e.g. send the mail
local function Finish(message, completed)
    local state = running
    wipe(queue)
    running = nil
    if message then Prefix(message) end
    if completed and state and state.onDone then state.onDone() end
    if BT.RefreshStockPanels then BT.RefreshStockPanels() end
end

-- job = { kind = "bank"|"mail", key, count, done, tries, reserved, used }
local Step
-- next tick only for the same run (after stop and restart no old tick keeps running)
local function Next(delay, token) C_Timer.After(delay, function() Step(token) end) end

function Step(token)
    local state = running
    if not state or state.token ~= token then return end
    local job = queue[1]
    if not job then return Finish(state.doneText, true) end
    local stillOpen = (job.kind == "bank" and BT.bankOpen) or (job.kind == "mail" and MailIsOpen())
    if not stillOpen then return Finish() end
    if job.done >= job.count then
        table.remove(queue, 1)
        return Next(0, token)
    end
    local containers = job.kind == "bank" and BT.BankContainers() or BT.BagContainers()
    local bag, slot, info = FindItem(containers, job.key, job.used)
    if not bag then
        table.remove(queue, 1)
        return Next(0, token)
    end
    if info.isLocked or (GetCursorInfo and GetCursorInfo()) then
        job.tries = job.tries + 1
        if job.tries > MAX_TRIES then table.remove(queue, 1) end
        return Next(STEP_DELAY, token)
    end
    local stack = tonumber(info.stackCount) or 1
    local take = math.min(stack, job.count - job.done)
    local target, targetSlot
    local merge = false
    if job.kind == "bank" then
        local room, locked
        target, targetSlot, room, locked = PartialStack(job.key, MaxStack(info.itemID))
        if target and locked then
            job.tries = job.tries + 1
            if job.tries > MAX_TRIES then table.remove(queue, 1) end
            return Next(STEP_DELAY, token)
        end
        if target then
            take, merge = math.min(take, room), true -- never more than fits, nothing stays on the cursor
        else
            target, targetSlot = FreeBagSlot(state.reserved)
        end
        if not target then return Finish(L["Taschen voll – Rest bleibt in der Bank."]) end
    else
        target = FreeMailSlot()
        if not target then return Finish(L["Alle Anhangplätze belegt – der Rest kommt mit dem nächsten Klick."], true) end
    end
    if ClearCursor then ClearCursor() end
    if take < stack then C_Container.SplitContainerItem(bag, slot, take) else C_Container.PickupContainerItem(bag, slot) end
    if job.kind == "bank" then
        C_Container.PickupContainerItem(target, targetSlot)
        -- a new stack's slot is taken; a stack being filled up may be filled further
        if not merge then state.reserved[target .. ":" .. targetSlot] = true end
    else
        ClickSendMailItemButton(target)
    end
    -- a source stack only partly taken stays usable for the rest
    if take >= stack then job.used[bag .. ":" .. slot] = true end
    job.done, job.tries = job.done + take, 0
    state.moved = state.moved + 1
    Next(STEP_DELAY, token)
end

local function Start(kind, items, doneText, onDone)
    if running then return end
    local byKey = {}
    for _, item in ipairs(items) do
        if item.count > 0 then
            local job = byKey[item.key]
            if job then
                job.count = job.count + item.count
            else
                job = { kind = kind, key = item.key, count = item.count, done = 0, tries = 0, used = {} }
                byKey[item.key] = job
                queue[#queue + 1] = job
            end
        end
    end
    if #queue == 0 then return end
    local token = {}
    running = { reserved = {}, moved = 0, doneText = doneText, onDone = onDone, token = token }
    if BT.RefreshStockPanels then BT.RefreshStockPanels() end -- button turns into "Stopp"
    Step(token)
end

-- Stop button: abort the running withdraw/attach; attached mail is not sent.
function BT.StopStockMove()
    if not running then return end
    running.onDone = nil
    Finish(L["Abgebrochen."])
end
function BT.StockMoveRunning() return running and true or false end

function BT.WithdrawNeeded()
    if not BT.bankOpen then return end
    local items = BT.BankWithdrawList()
    for _, item in ipairs(BT.MailSuggestions()) do
        if item.bank > 0 then items[#items + 1] = { key = item.key, count = item.bank } end
    end
    Start("bank", items, L["Benötigtes aus der Bank in die Taschen gelegt."])
end

-- Send as soon as everything is attached (subject: existing one or name of the first material).
local function SendNow(name, items)
    if not (MailIsOpen() and GetSendMailItem and GetSendMailItem(1) and SendMail) then return end
    local subject = SendMailSubjectEditBox and SendMailSubjectEditBox:GetText() or ""
    if subject == "" then subject = BT.ItemName(items[1].key) end
    SendMail(name, subject, "")
end

-- Mail to an own character: switch to "Senden", fill in recipient, attach materials, send.
function BT.MailPrepare(who, items)
    if not (MailIsOpen() and SendMailNameEditBox) then return end
    if MailFrame and SendMailFrame and not SendMailFrame:IsShown() and MailFrameTab_OnClick then
        pcall(MailFrameTab_OnClick, nil, 2)
    end
    local name = BT.MailRecipient(who)
    local current = SendMailNameEditBox:GetText() or ""
    if current ~= "" and current:lower() ~= name:lower() then
        -- different recipient with attachments: do not mix
        if GetSendMailItem and GetSendMailItem(1) then
            Prefix(L["Im Postfach hängt schon etwas für %s – erst senden."]:format(current))
            return
        end
    end
    SendMailNameEditBox:SetText(name)
    if SendMailNameEditBox.ClearFocus then SendMailNameEditBox:ClearFocus() end
    -- fill in the subject right away (stays on repeated clicks, a custom subject is not overwritten)
    if SendMailSubjectEditBox and SendMailSubjectEditBox.SetText and items[1] then
        local subject = SendMailSubjectEditBox:GetText() or ""
        if subject == "" then SendMailSubjectEditBox:SetText(BT.ItemName(items[1].key) or "") end
    end
    if BT.MailAutoSendOn() then
        Start("mail", items, nil, function() SendNow(name, items) end)
    else
        Start("mail", items, L["Angehängt – jetzt mit „Senden“ abschicken."])
    end
end

-- Count mailed materials as mail at the recipient right away (until they open their mailbox).
local pendingSend
local function NoteSend(recipient)
    if type(recipient) ~= "string" or recipient == "" then return end
    if issecretvalue and issecretvalue(recipient) then return end
    local items = {}
    for index = 1, ATTACHMENTS_MAX_SEND or 12 do
        local name, itemID, _, count = GetSendMailItem(index)
        local key = (itemID or name) and BT.ItemKeyFromLink(itemID, name and ("[" .. name .. "]"))
        if key then items[key] = (items[key] or 0) + (tonumber(count) or 1) end
    end
    local to = recipient:match("^%s*(.-)%s*$")
    pendingSend = (to ~= "" and next(items)) and { to = to:lower(), name = to, items = items } or nil
end

local function ApplySend()
    local sent = pendingSend
    pendingSend = nil
    if not (sent and BT.db) then return end
    Prefix(L["An %s gesendet."]:format(sent.name))
    -- full name first, else (only first name typed) the first name
    local target
    for id in pairs(BT.db.chars) do
        if id ~= BT.me and id:lower() == sent.to then target = id end
    end
    if not target then
        for id in pairs(BT.db.chars) do
            if id ~= BT.me and BT.MailName(id):lower() == sent.to then target = id end
        end
    end
    for id, rec in pairs(BT.db.chars) do
        if id == target then
            local mail = {}
            for key, count in pairs(BT.Source(id, "mail") or {}) do mail[key] = count end
            for key, count in pairs(sent.items) do mail[key] = (mail[key] or 0) + count end
            rec.mail = mail
            rec.ts = rec.ts or {}
            rec.ts.mail = time()
            break
        end
    end
    BT.Update()
end

-- ---------------------------------------------------------------------------------------------------------------
-- Window
local panels = {}

local function Row(panel, index)
    local row = panel.rows[index]
    if row then return row end
    row = CreateFrame("Button", nil, panel)
    row:SetSize(PANEL_WIDTH - 24, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 12, -28 - (index - 1) * ROW_HEIGHT)
    row:RegisterForClicks("LeftButtonUp")
    row.data = false
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.08)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", 0, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 20, 0)
    row.text:SetPoint("RIGHT", -40, 0)
    row.text:SetJustifyH("LEFT")
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", 0, 0)
    row:SetScript("OnEnter", function(self)
        if not self.data then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.data.tooltip then self.data.tooltip(GameTooltip) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self)
        if self.data and self.data.onClick and not running then self.data.onClick() end
    end)
    panel.rows[index] = row
    return row
end

local function Panel(name, title, anchorTo)
    local panel = panels[name]
    if panel then return panel end
    panel = CreateFrame("Frame", "BerufeTracker_" .. name, UIParent, "BasicFrameTemplateWithInset")
    panel:SetSize(PANEL_WIDTH, 120)
    -- belongs to bank/mailbox and always lies above the BerufeTracker window (which is "HIGH")
    panel:SetFrameStrata("DIALOG")
    panel:SetToplevel(true)
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint(1)
        Opt()[name .. "Pos"] = { point, relative, x, y }
    end)
    if panel.TitleText then panel.TitleText:SetText(title) end
    panel.rows = {}
    panel.button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.button:SetSize(PANEL_WIDTH - 24, 22)
    panel.button:SetPoint("BOTTOM", 0, 10)
    panel.anchorTo = anchorTo
    panel.more = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel:Hide()
    panels[name] = panel
    return panel
end

local function Place(panel, name)
    panel:ClearAllPoints()
    local pos = Opt()[name .. "Pos"]
    if type(pos) == "table" and pos[1] then
        panel:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
        return
    end
    local anchor = panel.anchorTo and _G[panel.anchorTo]
    if anchor and anchor.IsShown and anchor:IsShown() then
        panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
    else
        panel:SetPoint("LEFT", UIParent, "LEFT", 420, 80)
    end
end

local function Fill(panel, entries, emptyText)
    local shown = math.min(#entries, MAX_ROWS)
    for index = 1, shown do
        local row, data = Row(panel, index), entries[index]
        row.data = data
        row.icon:SetShown(data.icon ~= nil)
        if data.icon then row.icon:SetTexture(data.icon) end
        row.text:SetPoint("LEFT", data.icon and 20 or (data.indent and 20 or 0), 0)
        row.text:SetText(data.text)
        row.right:SetText(data.right or "")
        row:Show()
    end
    for index = shown + 1, #panel.rows do
        panel.rows[index].data = false
        panel.rows[index]:Hide()
    end
    panel.more:SetPoint("TOPLEFT", 12, -28 - shown * ROW_HEIGHT - 2)
    if #entries > MAX_ROWS then
        panel.more:SetText(L["… und %d weitere"]:format(#entries - MAX_ROWS))
    elseif #entries == 0 then
        panel.more:SetText(emptyText or "")
    else
        panel.more:SetText("")
    end
    local extra = (#entries > MAX_ROWS or #entries == 0) and 16 or 0
    panel:SetHeight(28 + shown * ROW_HEIGHT + extra + 44)
end

local function ItemIcon(key)
    local item = BT.ITEMS[key]
    if item and item.icon then return "Interface\\Icons\\" .. item.icon end
    -- new items from Recipes.lua have no icon in the data: ask the game (as in the material list)
    local get = C_Item and C_Item.GetItemIconByID
    local icon = item and item.id and get and get(item.id)
    if icon and not (issecretvalue and issecretvalue(icon)) then return icon end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function ItemLinkTooltip(tip, key)
    local item = BT.ITEMS[key]
    if item and item.id and tip.SetItemByID then
        tip:SetItemByID(item.id)
    else
        tip:AddLine(BT.ItemName(key), 1, 1, 1)
    end
end

-- Header of a group ("Du brauchst:", "<Name> braucht:"); a click applies to the whole group.
local function GroupHeader(text, hint, onClick)
    return {
        text = "|cffffd100" .. text .. "|r",
        right = "|cff66ccff" .. L["alles"] .. "|r",
        tooltip = function(tip)
            tip:AddLine(text, 1, 1, 1)
            tip:AddLine(hint, 0.8, 0.8, 0.8, true)
        end,
        onClick = onClick,
    }
end

local function RefreshBank()
    local panel = panels.BankPanel
    if not panel then return end
    if not (BT.bankOpen and BT.StockHelperOn()) then return panel:Hide() end
    local entries = {}
    -- for the logged-in character themselves
    local own = BT.BankWithdrawList()
    if #own > 0 then
        entries[#entries + 1] = GroupHeader(L["Du brauchst:"], L["Klick: alles davon entnehmen."], function() Start("bank", own) end)
    end
    for _, item in ipairs(own) do
        entries[#entries + 1] = {
            icon = ItemIcon(item.key),
            text = BT.ItemName(item.key),
            right = "×" .. item.count,
            tooltip = function(tip)
                ItemLinkTooltip(tip, item.key)
                tip:AddLine(" ")
                tip:AddDoubleLine(L["Für deine Berufe gebraucht"], item.need, 1, 0.82, 0, 1, 1, 1)
                tip:AddDoubleLine(L["In den Taschen"], item.bags, 1, 0.82, 0, 1, 1, 1)
                tip:AddDoubleLine(L["Aus der Bank nehmen"], item.count, 1, 0.82, 0, 0.3, 1, 0.3)
                tip:AddLine(L["Klick: nur dieses Material entnehmen."], 0.6, 0.6, 0.6, true)
            end,
            onClick = function() Start("bank", { item }) end,
        }
    end
    -- for other characters: spare in the bank, then mail them at the mailbox
    local groups = {}
    for _, item in ipairs(BT.MailSuggestions()) do
        if item.bank > 0 then
            local group = groups[item.who]
            if not group then
                group = {}
                groups[item.who] = group
                entries[#entries + 1] = GroupHeader(L["%s braucht:"]:format(BT.MailName(item.who)),
                    L["Klick: alles für diesen Charakter entnehmen, danach am Briefkasten verschicken."],
                    function() Start("bank", group) end)
            end
            local take = { key = item.key, count = item.bank }
            group[#group + 1] = take
            entries[#entries + 1] = {
                icon = ItemIcon(item.key),
                text = BT.ItemName(item.key),
                right = "×" .. item.bank,
                tooltip = function(tip)
                    ItemLinkTooltip(tip, item.key)
                    tip:AddLine(" ")
                    tip:AddDoubleLine(L["%s fehlen noch"]:format(BT.MailName(item.who)), item.missing, 1, 0.82, 0, 1, 1, 1)
                    tip:AddDoubleLine(L["Aus der Bank nehmen"], item.bank, 1, 0.82, 0, 0.3, 1, 0.3)
                    tip:AddLine(L["Nur, was du für deine eigenen Berufe nicht brauchst."], 0.6, 0.6, 0.6, true)
                    tip:AddLine(L["Klick: nur dieses Material entnehmen."], 0.6, 0.6, 0.6, true)
                end,
                onClick = function() Start("bank", { take }) end,
            }
        end
    end
    if #entries == 0 and not running then return panel:Hide() end
    Fill(panel, entries)
    panel.button:SetText(running and L["Stopp"] or L["Alles Benötigte entnehmen"])
    panel.button:SetEnabled(true)
    if not panel:IsShown() then
        Place(panel, "BankPanel")
        panel:Show()
    end
end

local function RefreshMail()
    local panel = panels.MailPanel
    if not panel then return end
    if not (MailIsOpen() and BT.StockHelperOn()) then
        BT.mailOpen = BT.mailOpen and MailIsOpen()
        return panel:Hide()
    end
    -- only what is in the bags (nothing can be mailed from the bank at the mailbox)
    local entries, groups = {}, {}
    for _, item in ipairs(BT.MailSuggestions()) do
        if item.count > 0 then
            local group = groups[item.who]
            if not group then
                group = { who = item.who, items = {} }
                groups[item.who] = group
                groups[#groups + 1] = group
                entries[#entries + 1] = GroupHeader(L["%s braucht:"]:format(BT.MailName(item.who)),
                    L["Klick: alles, was du übrig hast, an diesen Charakter senden."],
                    function() BT.MailPrepare(group.who, group.items) end)
            end
            group.items[#group.items + 1] = item
            entries[#entries + 1] = {
                icon = ItemIcon(item.key),
                text = BT.ItemName(item.key),
                right = "×" .. item.count,
                tooltip = function(tip)
                    ItemLinkTooltip(tip, item.key)
                    tip:AddLine(" ")
                    tip:AddDoubleLine(L["%s fehlen noch"]:format(BT.MailName(item.who)), item.missing, 1, 0.82, 0, 1, 1, 1)
                    tip:AddDoubleLine(L["Aus deinen Taschen senden"], item.count, 1, 0.82, 0, 0.3, 1, 0.3)
                    tip:AddLine(L["Nur, was du für deine eigenen Berufe nicht brauchst."], 0.6, 0.6, 0.6, true)
                    tip:AddLine(L["Klick: nur dieses Material senden."], 0.6, 0.6, 0.6, true)
                end,
                onClick = function() BT.MailPrepare(item.who, { item }) end,
            }
        end
    end
    if #entries == 0 and not running then return panel:Hide() end
    Fill(panel, entries)
    local first = groups[1]
    panel.button:SetText(running and L["Stopp"] or (first and (BT.MailAutoSendOn() and L["An %s senden"] or L["Für %s anhängen"]):format(BT.MailName(first.who))) or "")
    panel.button:SetEnabled(true)
    panel.button.group = first
    if not panel:IsShown() then
        Place(panel, "MailPanel")
        panel:Show()
    end
end

function BT.RefreshStockPanels()
    RefreshBank()
    RefreshMail()
end

local function Init()
    local bank = Panel("BankPanel", L["Aus der Bank holen"], "BankFrame")
    bank.button:SetScript("OnClick", function()
        if running then return BT.StopStockMove() end
        BT.WithdrawNeeded()
    end)
    local mail = Panel("MailPanel", L["Post an deine Charaktere"], "MailFrame")
    mail.button:SetScript("OnClick", function(self)
        if running then return BT.StopStockMove() end
        local group = self.group
        if group then BT.MailPrepare(group.who, group.items) end
    end)
end

-- Observe SendMail afterwards (secure hook, changes nothing); once on login or first mailbox.
local hooked, mailHideHooked = false, false
local function CloseMail()
    BT.mailOpen = false
    if panels.MailPanel then panels.MailPanel:Hide() end
end
-- Mail window closes with the mailbox (MailFrame only exists once it has been open)
local function HookMailFrame()
    if mailHideHooked or not (MailFrame and MailFrame.HookScript) then return end
    mailHideHooked = true
    MailFrame:HookScript("OnHide", CloseMail)
end
local function HookSendMail()
    if hooked or not (hooksecurefunc and SendMail) then return end
    hooked = true
    hooksecurefunc("SendMail", function(recipient) NoteSend(recipient) end)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Init()
        HookSendMail()
    elseif event == "BANKFRAME_OPENED" then
        BT.bankOpen = true
        if not MailIsOpen() then CloseMail() end
        C_Timer.After(0.6, RefreshBank) -- after the bank scan in Core.lua
    elseif event == "BANKFRAME_CLOSED" then
        if panels.BankPanel then panels.BankPanel:Hide() end
    elseif event == "MAIL_SHOW" then
        BT.mailOpen = true
        HookSendMail()
        HookMailFrame()
        C_Timer.After(0.6, RefreshMail)
    elseif event == "MAIL_CLOSED" then
        CloseMail()
    elseif event == "MAIL_SEND_SUCCESS" then
        ApplySend()
    elseif event == "MAIL_FAILED" then
        pendingSend = nil
    end
end)
events:RegisterEvent("PLAYER_LOGIN")
for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED" }) do
    pcall(events.RegisterEvent, events, event)
end
