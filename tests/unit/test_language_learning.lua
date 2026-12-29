-- Selection-to-sentence-pairs and native viewer wiring. No provider or device needed.
local script = debug.getinfo(1, "S").source:gsub("^@", "")
local root = script:match("^(.*)/tests/unit/") or "."
package.path = root .. "/?.lua;" .. root .. "/tests/lib/?.lua;" .. package.path
require("mock_koreader")

local json = require("json")
local Learn = require("koassistant_language_learning")
local Actions = require("prompts/actions")
local Builder = require("message_builder")

local passed = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if not ok then error(name .. ": " .. tostring(err), 0) end
    passed = passed + 1
    print("    ✓ " .. name)
end

local function fixture(mode)
    local pairs = {
        { original = "I have time, but I'm cold.", translation = "Tengo tiempo, pero tengo frío.",
            vocabulary = {
                { word = "Tengo", lemma = "tener", meaning = "I have", grammar = "First-person singular present." },
                { word = "frío", lemma = "frío", meaning = "cold", grammar = "Tener frío means to be cold." },
            }},
        { original = "I want to explore.", translation = "Quiero explorar.",
            vocabulary = {{ word = "Quiero", lemma = "querer", meaning = "I want" }} },
    }
    if mode == "reverse" then
        for _, pair in ipairs(pairs) do
            pair.original, pair.translation = pair.translation, pair.original
        end
    end
    local source = pairs[1].original .. "\n" .. pairs[2].original
    return json.encode{mode = mode, learning_language = "Spanish", explanation_language = "English", pairs = pairs}, source
end

test("forward pairs preserve selected text, accented word and contextual grammar", function()
    local raw, source = fixture("forward")
    local data = assert(Learn.parse(raw, source))
    assert(#data.pairs == 2 and data.mode == "forward")
    local html, links = Learn.render(data, true)
    assert(html:find("I have time", 1, true) < html:find("Tengo", 1, true))
    assert(links[1].word == "Tengo" and links[1].gloss.lemma == "tener")
    assert(links[5].word == "frío" and links[5].gloss.meaning == "cold")
    assert(links[2].gloss == nil)
    assert(links[4].word == "tengo" and links[4].gloss.lemma == "tener")
    assert(Learn.lookupLink(links, "https://koassistant.invalid/learn/5") == links[5])
end)

test("Spanish-original mode links the original and can hide translations", function()
    local raw, source = fixture("reverse")
    local data = assert(Learn.parse(raw, source))
    local html, links = Learn.render(data, false)
    assert(html:find("Tengo", 1, true) and not html:find("I have time", 1, true))
    assert(#links == 7 and links[1].gloss.lemma == "tener")
    local revealed = Learn.render(data, true)
    assert(revealed:find("I have time", 1, true))
end)

test("fenced response plus whitespace reflow", function()
    local raw, source = fixture("forward")
    assert(Learn.parse("```json\n" .. raw .. "\n```", source:gsub("\n", "   ")))
end)

test("malformed, incomplete and re-ordered source is rejected", function()
    local raw, source = fixture("forward")
    assert(not Learn.parse(raw:sub(1, -8), source))
    assert(not Learn.parse(raw, source .. " Omitted sentence."))
    assert(not Learn.parse(raw, "I want to explore. I have time, but I'm cold."))
    assert(not Learn.parse("Sorry, no translation.", source))
    assert(not Learn.parse('{"mode":"forward","pairs":[]}', source))
end)

test("punctuation is retained and generated links cannot open external URLs", function()
    local source = "Really <now>?"
    local raw = json.encode{ mode="forward", learning_language="Spanish", explanation_language="English",
        pairs={{original=source, translation="¿Ahora? <sí>", vocabulary={{word="Ahora", meaning="now"}}}}}
    local data = assert(Learn.parse(raw, source))
    local html, links = Learn.render(data, true)
    assert(html:find("&lt;now&gt;", 1, true))
    assert(html:find("¿Ahora?", 1, true))
    assert(not html:find("<sí>", 1, true))
    assert(links[1].word == "Ahora")
    assert(not Learn.lookupLink(links, "https://example.com/learn/1"))
    assert(not Learn.lookupLink(links, "https://koassistant.invalid/learn/999"))
end)

test("highlight action uses selected text and independent languages", function()
    local a = Actions.highlight.language_learning
    assert(a.context == "highlight" and a.in_highlight_menu == 8)
    assert(a.use_surrounding_context == false and a.include_book_context == false and a.storage_key == "__SKIP__")
    local msg = Builder.build{ prompt=a, context="highlight",
        data={ highlighted_text="I have time.", translation_language="Spanish", dictionary_language="German",
            response_language="English" }}
    -- The builder returns the prompt string (or a user-message table in later versions).
    if type(msg) == "table" then msg = msg.content or msg.user_message or msg.user_prompt end
    assert(type(msg) == "string")
    assert(msg:find("Spanish", 1, true) and msg:find("German", 1, true))
    assert(msg:find("I have time.", 1, true) and msg:find('"pairs"', 1, true))
    assert(not msg:find("{highlighted_text}", 1, true))
end)

-- Stub the KOReader UI at the exact public widget interfaces the viewer uses.
-- Restore loaded modules afterwards to keep the repository's shared test runner isolated.
test("tap opens contextual card, hide/reveal rebuilds, close restores prior screen", function()
    local previous, absent = {}, {}
    local function stub(name, value)
        if package.loaded[name] == nil then absent[#absent + 1] = name
        else previous[name] = package.loaded[name] end
        package.loaded[name] = value
    end
    local shown, closed, captures = {}, {}, {}
    local function widget(name, height)
        return {new = function(_, cfg)
            captures[name] = cfg
            cfg.getHeight = function() return height or 40 end
            cfg.getSize = function() return {h=height or 40,w=500} end
            return cfg
        end}
    end
    local function run()
        stub("ui/widget/container/inputcontainer", {extend=function(_, cls)
            cls.new=function(_, obj) setmetatable(obj,{__index=cls}); obj:init(); return obj end
            return cls
        end})
        for _, name in ipairs({"framecontainer","centercontainer"}) do stub("ui/widget/container/"..name, widget(name)) end
        for _, name in ipairs({"verticalgroup","scrollhtmlwidget","titlebar","buttontable","buttondialog","infomessage"}) do
            stub("ui/widget/"..name, widget(name))
        end
        stub("device",{screen={scaleBySize=function(_, n) return n end}, hasKeys=function() return false end})
        stub("ui/uimanager",{show=function(_, w) shown[#shown+1]=w end,close=function(_,w) closed[#closed+1]=w end,setDirty=function()end})
        stub("ui/font",{getFace=function() return {} end})
        stub("ui/geometry",{new=function(_, cfg) return cfg end})
        stub("ui/size",{padding={large=10},radius={window=4}})
        stub("ffi/blitbuffer",{COLOR_WHITE=255})
        stub("koassistant_ui.constants",{CHAT_WIDTH=function()return 560 end, CHAT_HEIGHT=function()return 800 end,
            CHAT_REGION=function()return {w=600,h=840} end})
        -- Force fresh load with stubs, restore the module afterwards.
        stub("koassistant_language_viewer", nil)
        local V = require("koassistant_language_viewer")
        local raw, src = fixture("reverse")
        V.show(assert(Learn.parse(raw, src)), nil, "demo.epub")
        local view = shown[1]
        assert(view and captures.scrollhtmlwidget.html_body:find("I have time",1,true))
        assert(captures.scrollhtmlwidget.default_font_size == 18)
        captures.scrollhtmlwidget.html_link_tapped_callback({uri="https://koassistant.invalid/learn/1"})
        assert(shown[2].title:find("tener",1,true) and shown[2].title:find("I have",1,true))
        captures.buttondialog.buttons[1][1].callback()
        assert(closed[1] == shown[2])
        captures.buttontable.buttons[1][1].callback()
        assert(not captures.scrollhtmlwidget.html_body:find("I have time",1,true))
        captures.buttontable.buttons[1][1].callback()
        assert(captures.scrollhtmlwidget.html_body:find("I have time",1,true))
        captures.buttontable.buttons[1][2].callback()
        assert(closed[2] == view)
    end
    local ok, err = pcall(run)
    for name,value in pairs(previous) do package.loaded[name] = value end
    for _, name in ipairs(absent) do package.loaded[name] = nil end
    if not ok then error(err) end
end)

print("Language learning: " .. passed .. " tests passed")
return true
