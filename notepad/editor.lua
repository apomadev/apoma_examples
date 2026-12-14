-- Lite XL's settings for this machine (its user module, init.lua): one plain page, like paper
local core = require "core"
local common = require "core.common"
local config = require "core.config"
local style = require "core.style"
local DocView = require "core.docview"

config.always_show_tabs = false
config.tab_close_button = false
config.transitions = false
config.highlight_current_line = false
config.scroll_past_end = false
config.line_limit = 100000            -- no line down the page
config.fps = 20
config.plugins.linewrapping = common.merge(config.plugins.linewrapping, { mode = "word", enable_by_default = true })

style.code_font = renderer.font.load(DATADIR .. "/fonts/FiraSans-Regular.ttf", 28 * SCALE)
local paper, ink = { common.color "#fbf8ef" }, { common.color "#25252b" }
style.background, style.background2, style.background3 = paper, paper, paper
style.text, style.caret, style.accent = ink, { common.color "#2a62c8" }, ink
style.selection = { common.color "#b9d2f5" }
style.dim, style.divider = { common.color "#8a8a8a" }, { common.color "#d8d3c4" }
for name in pairs(style.syntax) do style.syntax[name] = ink end

-- no line numbers: a margin
function DocView:get_gutter_width() return 24 * SCALE, 0 end
function DocView:draw_line_gutter() return self:get_line_height() end

core.status_view:hide()
core.add_thread(function() core.root_view:open_doc(core.open_doc()) end)
