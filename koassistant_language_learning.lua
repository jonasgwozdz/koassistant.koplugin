--- Pure parser and HTML renderer for the interleaved language-learning view.
--- Model-provided text is data, never HTML or a link target.
local json = require("json")
local Learn = {}

local function nonempty(value)
    return type(value) == "string" and value:find("%S") ~= nil
end

local function compact(s)
    -- Selection and sentences can wrap differently on screen.
    return (s:gsub("%s+", ""))
end

local function stripPunctuation(s)
    s = s:gsub("^[%p]+", ""):gsub("[%p]+$", "")
    -- Lua patterns are byte-oriented: handle common Unicode edge punctuation
    -- as complete strings rather than putting multibyte bytes in a class.
    local punctuation = { "¿", "¡", "«", "»", "“", "”", "‘", "’", "…", "—", "–", "。", "！", "？", "、", "，", "；", "：" }
    local changed
    repeat
        changed = false
        for _, p in ipairs(punctuation) do
            if s:sub(1, #p) == p then s = s:sub(#p + 1); changed = true end
            if s:sub(-#p) == p then s = s:sub(1, -#p - 1); changed = true end
        end
        local trimmed = s:gsub("^[%p]+", ""):gsub("[%p]+$", "")
        if trimmed ~= s then s = trimmed; changed = true end
    until not changed
    return s
end

function Learn.parse(raw, selection)
    if not nonempty(raw) or not nonempty(selection) then return nil end
    local body = raw:match("^%s*```json%s*\n(.-)\n%s*```%s*$")
        or raw:match("^%s*```%s*\n(.-)\n%s*```%s*$") or raw
    local ok, data = pcall(json.decode, body)
    if not ok or type(data) ~= "table" or (data.mode ~= "forward" and data.mode ~= "reverse")
        or not nonempty(data.learning_language) or not nonempty(data.explanation_language)
        or type(data.pairs) ~= "table" or #data.pairs == 0 then return nil end
    local originals = {}
    local pairs = {}
    for _, pair in ipairs(data.pairs) do
        if type(pair) ~= "table" or not nonempty(pair.original) or not nonempty(pair.translation) then return nil end
        originals[#originals + 1] = pair.original
        local clean = { original = pair.original, translation = pair.translation, vocabulary = {} }
        if type(pair.vocabulary) == "table" then
            for _, item in ipairs(pair.vocabulary) do
                if type(item) == "table" and nonempty(item.word) and nonempty(item.meaning) then
                    local word = stripPunctuation(item.word)
                    if nonempty(word) then
                        local entry = {
                            word = word,
                            lemma = nonempty(item.lemma) and item.lemma or word,
                            meaning = item.meaning,
                            grammar = nonempty(item.grammar) and item.grammar or nil,
                        }
                        clean.vocabulary[word] = entry
                        local lower = word:lower()
                        if not clean.vocabulary[lower] then clean.vocabulary[lower] = entry end
                    end
                end
            end
        end
        pairs[#pairs + 1] = clean
    end
    -- Reject truncated, re-ordered or paraphrased source rather than presenting
    -- a model's invented quotation as the book. Ignore only whitespace.
    if compact(table.concat(originals, " ")) ~= compact(selection) then return nil end
    return { mode = data.mode, learning_language = data.learning_language,
        explanation_language = data.explanation_language, pairs = pairs }
end

local function escape(s)
    return (s:gsub("[&<>\"]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }))
end

-- Map numeric link targets back to the exact word in the sentence. No
-- model-supplied href or URI ever appears in the HTML.
function Learn.render(data, show_translation)
    local html, links = {}, {}
    local function learnerLine(text, pair)
        -- Whitespace-delimited tokens suit the initial use case (Spanish and
        -- other space-separated languages); punctuation remains visible.
        return (text:gsub("%S+", function(token)
            local word = stripPunctuation(token)
            if not nonempty(word) then return escape(token) end
            local gloss = pair.vocabulary[word] or pair.vocabulary[word:lower()]
            links[#links + 1] = { word = word, gloss = gloss, sentence = text }
            return '<a href="https://koassistant.invalid/learn/' .. #links .. '">' .. escape(token) .. '</a>'
        end))
    end
    for _, pair in ipairs(data.pairs) do
        local first = data.mode == "reverse" and learnerLine(pair.original, pair) or escape(pair.original)
        local second = ""
        if show_translation then
            second = '<p class="translation">' .. (data.mode == "forward" and learnerLine(pair.translation, pair)
                or escape(pair.translation)) .. '</p>'
        end
        html[#html + 1] = '<div class="pair"><p class="original">' .. first .. '</p>' .. second .. '</div>'
    end
    return table.concat(html), links
end

function Learn.lookupLink(links, uri)
    if type(uri) ~= "string" then return nil end
    local index = uri:match("^https://koassistant%.invalid/learn/(%d+)$")
    return index and links[tonumber(index)] or nil
end

return Learn
