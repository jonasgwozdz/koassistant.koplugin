--- Language-learning view: sentence pairs in an e-ink friendly scroll window,
--- local contextual word cards, and an optional hide/reveal translation mode.
local Device = require("device")
local Screen = Device.screen
local UIManager = require("ui/uimanager")
local InputContainer = require("ui/widget/container/inputcontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local VerticalGroup = require("ui/widget/verticalgroup")
local ScrollHtmlWidget = require("ui/widget/scrollhtmlwidget")
local TitleBar = require("ui/widget/titlebar")
local ButtonTable = require("ui/widget/buttontable")
local ButtonDialog = require("ui/widget/buttondialog")
local InfoMessage = require("ui/widget/infomessage")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local Size = require("ui/size")
local Blitbuffer = require("ffi/blitbuffer")
local _ = require("koassistant_gettext")
local T = require("ffi/util").template
local Constants = require("koassistant_ui.constants")
local Learn = require("koassistant_language_learning")

local CSS = [[
@page { margin: 0; font-family: 'Noto Sans'; }
body { margin: 0; padding: 0; text-align: left; line-height: 1.4; }
.pair { border-bottom: 1px solid #999; padding-bottom: 0.7em; margin-bottom: 0.7em; }
.original { margin: 0.2em 0; font-weight: normal; }
.translation { margin: 0.35em 0 0.15em; color: #333; font-size: 0.96em; }
a { color: #000; text-decoration: underline; }
]]

local Viewer = InputContainer:extend{ data = nil, ui = nil, show_translation = true }

function Viewer:init()
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end
    self:_build()
end

function Viewer:_build()
    local width, height = Constants.CHAT_WIDTH(), Constants.CHAT_HEIGHT()
    local pad = Size.padding.large
    local titlebar = TitleBar:new{
        width = width, align = "left", with_bottom_line = true,
        title = T(_("Language Learning · %1"), self.data.learning_language),
        title_face = Font:getFace("smallinfofont"),
        close_callback = function() self:onClose() end,
        show_parent = self,
    }
    local buttons = ButtonTable:new{
        width = width - 2 * pad, show_parent = self, zero_sep = true,
        buttons = { {
            { text = self.show_translation and _("Hide translation") or _("Show translation"),
                callback = function()
                    local ratio = self.content and self.content.getScrolledRatio and self.content:getScrolledRatio()
                    self.show_translation = not self.show_translation
                    self:_build()
                    if ratio and self.content.scrollToRatio then
                        self.content:scrollToRatio(ratio)
                    end
                    UIManager:setDirty(self, "partial")
                end },
            { text = _("Close"), callback = function() self:onClose() end },
        } },
    }
    local html, links = Learn.render(self.data, self.show_translation)
    self.links = links
    local content_height = math.max(Screen:scaleBySize(40), height - titlebar:getHeight() - buttons:getSize().h - 2 * pad)
    local content = ScrollHtmlWidget:new{
        html_body = html, css = CSS,
        default_font_size = Screen:scaleBySize(18),
        width = width - 2 * pad, height = content_height, dialog = self,
        html_link_tapped_callback = function(link)
            local selected = link and Learn.lookupLink(self.links, link.uri)
            if selected then self:showWord(selected) end
        end,
    }
    self.content = content
    local frame = FrameContainer:new{
        padding = 0, margin = 0, radius = Size.radius.window, background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            titlebar,
            FrameContainer:new{ padding = pad, bordersize = 0, content },
            CenterContainer:new{ dimen = Geom:new{ w = width, h = buttons:getSize().h }, buttons },
        },
    }
    self.frame = frame
    self[1] = CenterContainer:new{ dimen = Geom:new(Constants.CHAT_REGION()), frame }
end

function Viewer:showWord(selected)
    local gloss = selected.gloss
    local title = selected.word
    if gloss then
        if gloss.lemma ~= selected.word then title = title .. " (" .. gloss.lemma .. ")" end
        title = title .. "\n\n" .. gloss.meaning
        if gloss.grammar then title = title .. "\n\n" .. gloss.grammar end
    else
        title = title .. "\n\n" .. _("No contextual definition was returned for this word.")
    end
    title = title .. "\n\n" .. selected.sentence
    local dialog
    local row = {}
    if self.ui and self.ui.dictionary then
        row[#row + 1] = { text = _("Dictionary"), callback = function()
            UIManager:close(dialog)
            self.ui.dictionary._koassistant_non_reader_lookup = true
            self.ui.dictionary._koassistant_lookup_book = self.document_path
            self.ui.dictionary:onLookupWord(selected.word)
        end }
    end
    row[#row + 1] = { text = _("Close"), callback = function() UIManager:close(dialog) end }
    dialog = ButtonDialog:new{ title = title, buttons = { row } }
    UIManager:show(dialog)
end

function Viewer:onClose()
    UIManager:close(self)
    return true
end

function Viewer:onShow()
    UIManager:setDirty(self, "partial")
    return true
end

function Viewer:onCloseWidget()
    UIManager:setDirty(nil, function() return "partial", self.frame and self.frame.dimen end)
end

function Viewer.show(data, ui, document_path)
    if not data then
        UIManager:show(InfoMessage:new{ text = _("No sentence pairs available.") })
        return
    end
    UIManager:show(Viewer:new{ data = data, ui = ui, document_path = document_path })
end

return Viewer
