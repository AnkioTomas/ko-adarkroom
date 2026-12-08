-- This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
-- If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.
--[[--
KOReader 宿主适配：UIManager 显示/定时，LuaSettings 存档（<数据目录>/.moon/game/adarkroom/save.lua，见 core 同级 storage.lua）。
--]]
local Interface = require("adarkroom.host.interface")

local Host = {}
Host.__index = Host

function Host.new(opts)
    local self = setmetatable({ opts = opts or {} }, Host)
    return Interface.check(self)
end

function Host:_store()
    if not self.store then
        if self.opts.state_path then
            self.store = require("luasettings"):open(self.opts.state_path)
        else
            self.store = require("adarkroom.storage").open()
        end
    end
    return self.store
end

function Host:showScreen(view)
    local UIManager = require("ui/uimanager")
    local Screen = require("adarkroom.ui.screen")
    local old = self.widget
    self.widget = Screen.open(view, function()
        self.widget = nil
        if view.on_close then view.on_close() end
    end)
    UIManager:show(self.widget, "ui")
    if old then UIManager:close(old, "ui") end
end

--- 带小数的单调时钟：冷却进度条按它平滑走动（os.time 只有整秒）。
function Host:now()
    local ok, t = pcall(require, "ui/time")
    if ok and t and t.now and t.to_s then return t.to_s(t.now()) end
    return os.time()
end

function Host:closeScreen()
    if self.widget then
        require("ui/uimanager"):close(self.widget)
        self.widget = nil
    end
end

function Host:schedule(seconds, fn)
    require("ui/uimanager"):scheduleIn(seconds, fn)
    return fn
end

function Host:unschedule(handle)
    require("ui/uimanager"):unschedule(handle)
end

function Host:loadState() return self:_store():readSetting("state") end

function Host:saveState(state)
    local s = self:_store()
    s:saveSetting("state", state)
    s:flush()
end

function Host:getSetting(key, default)
    local v = self:_store():readSetting("setting_" .. key)
    if v == nil then return default end
    return v
end

function Host:setSetting(key, value)
    local s = self:_store()
    s:saveSetting("setting_" .. key, value)
    s:flush()
end

--- 游戏界面是否还在最上层。上面盖着库存页（TextViewer）、提示框等浮层时为 false，
--- 引擎据此推迟重绘，免得把浮层压回下面（见 engine.lua 的 render）。
function Host:isForeground()
    if not self.widget then return true end -- 还没画出第一屏，不算被盖住
    local UIManager = require("ui/uimanager")
    local stack = UIManager._window_stack
    local top = stack and stack[#stack] and stack[#stack].widget
    return top == nil or top == self.widget
end

--- 可滚动的全文（库存太长时界面里放不下）。on_close 在关掉后回调，用来补画游戏界面。
function Host:showText(title, text, on_close)
    local TextViewer = require("ui/widget/textviewer")
    require("ui/uimanager"):show(TextViewer:new{
        title = title, text = text, justified = false,
        -- UIManager:show 会把非模态窗口插到最上面那个模态窗口之下；游戏界面本身是模态的，
        -- 所以这里不加 modal 的话，库存页会永远被压在游戏界面下面（点了像没反应）。
        -- 顺手也挡住点空白处漏到下方按钮的误触。
        modal = true,
        close_callback = on_close,
    })
end

function Host:notify(text)
    local InfoMessage = require("ui/widget/infomessage")
    require("ui/uimanager"):show(InfoMessage:new{ text = text, timeout = 2 })
end

return Host
