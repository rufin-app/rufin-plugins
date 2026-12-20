-- Kugou, kugou.com: lyrics timed word by word (KRC), with Chinese translations and readings.

local SEARCH = "https://mobileservice.kugou.com/api/v3/search/song"
local CANDIDATES = "https://lyrics.kugou.com/search"
local DOWNLOAD = "https://lyrics.kugou.com/download"

-- What Kugou writes in place of lyrics: for a song without words, and for one it has none for.
local INSTRUMENTAL = "纯音乐，请欣赏"
local NO_LYRICS = "酷狗音乐就是歌多"
-- A KRC file is "krc1", then zlib XORed with this key.
local KRC_KEY = { 64, 71, 97, 119, 94, 50, 116, 71, 81, 54, 49, 45, 206, 210, 110, 105 }
-- The longest name before a colon that makes a line a credit, such as "作词：" or "Written by:".
local CREDIT_LABEL = 24

local function trimmed(value)
    return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
end

-- A string with something in it, or nil.
local function worded(value)
    if type(value) == "string" and string.find(value, "%S") then
        return value
    end
    return nil
end

local function named(value)
    return if type(value) == "string" then value else ""
end

local function get(url, query)
    local answer = rufin.http.request({ url = url, query = query })
    if answer.status < 200 or answer.status >= 300 then
        error("Kugou answered " .. answer.status)
    end
    local decoded = rufin.json.decode(answer.body)
    return if type(decoded) == "table" then decoded else {}
end

local function time(millis)
    return string.format("%02d:%02d.%03d", millis // 60000, millis % 60000 // 1000, millis % 1000)
end

-- The text of a KRC file.
local function krc_text(content)
    local packed = rufin.text.from_base64(content)
    if string.sub(packed, 1, 4) ~= "krc1" then
        error("Kugou answered no KRC")
    end
    local bytes = buffer.fromstring(string.sub(packed, 5))
    for index = 0, buffer.len(bytes) - 1 do
        local key = KRC_KEY[index % #KRC_KEY + 1]
        buffer.writeu8(bytes, index, bit32.bxor(buffer.readu8(bytes, index), key))
    end
    local text = rufin.zlib.inflate(buffer.tostring(bytes))
    if string.sub(text, 1, 3) == "\u{FEFF}" then
        text = string.sub(text, 4)
    end
    return text
end

-- One KRC line, `[start,length]<offset,length,0>word<offset,…`, its words' times counted from
-- the line's start: its start, its words as an LRC line with a time before each word and its
-- end after it, and its words alone.
local function krc_line(line)
    local start, rest = string.match(line, "^%[(%d+),%d+%](.*)$")
    if not start then
        return nil
    end
    start = tonumber(start)
    local tag = "<(%d+),(%d+),%-?%d+>"
    local parts, text = { "[" .. time(start) .. "]" }, {}
    local first, last, offset, length = string.find(rest, tag)
    -- Words before the first time, or a line without word times, go with the line's time.
    local untimed = string.sub(rest, 1, (first or #rest + 1) - 1)
    table.insert(parts, untimed)
    table.insert(text, untimed)
    while first do
        local next_first, next_last, next_offset, next_length = string.find(rest, tag, last + 1)
        local word = string.sub(rest, last + 1, (next_first or #rest + 1) - 1)
        local from = start + tonumber(offset)
        table.insert(parts, "<" .. time(from) .. ">" .. word .. "<" .. time(from + tonumber(length)) .. ">")
        table.insert(text, word)
        first, last, offset, length = next_first, next_last, next_offset, next_length
    end
    return start, table.concat(parts), table.concat(text)
end

-- Whether a line credits someone: a short name, then a colon.
local function credit(text)
    local colon = string.find(text, ":", 1, true)
    local wide = string.find(text, "：", 1, true)
    if wide and (not colon or wide < colon) then
        colon = wide
    end
    if not colon or colon == 1 then
        return false
    end
    local label = string.sub(text, 1, colon - 1)
    return (utf8.len(label) or #label) <= CREDIT_LABEL
end

-- The translations and readings a KRC's `[language:…]` tag holds: a list of texts by type,
-- 1 a translation of each line and 0 a reading of each word, line by line.
local function companions(tag)
    local decoded = rufin.json.decode(rufin.text.from_base64(tag))
    local found = {}
    for _, part in if type(decoded) == "table" and type(decoded.content) == "table" then decoded.content else {} do
        if type(part) == "table" and type(part.type) == "number" and type(part.lyricContent) == "table" then
            local lines = {}
            for index, words in part.lyricContent do
                local joined = {}
                for _, word in if type(words) == "table" then words else {} do
                    table.insert(joined, named(word))
                end
                lines[index] = trimmed(table.concat(joined))
            end
            found[part.type] = lines
        end
    end
    return found
end

-- The texts of a KRC file, or nil when it holds no words.
local function krc_texts(krc)
    local tags, lines = {}, {}
    for line in string.gmatch(krc, "[^\r\n]+") do
        local name, value = string.match(trimmed(line), "^%[(%a+):(.*)%]$")
        if name then
            tags[string.lower(name)] = value
        else
            local start, converted, text = krc_line(trimmed(line))
            if start then
                table.insert(lines, { start = start, converted = converted, text = trimmed(text) })
            end
        end
    end
    -- Kugou opens with the song's name, "Title - Artist", and its credits.
    local function names_song(text)
        if not string.find(text, " - ", 1, true) then
            return false
        end
        local title, artist = worded(tags.ti), worded(tags.ar)
        return (title == nil and artist == nil)
            or (title ~= nil and string.find(text, title, 1, true) ~= nil)
            or (artist ~= nil and string.find(text, artist, 1, true) ~= nil)
    end
    for index, line in lines do
        if line.text ~= "" and not (index == 1 and names_song(line.text)) and not credit(line.text) then
            break
        end
        line.skipped = true
    end
    local sung = {}
    for index, line in lines do
        if not line.skipped and line.text ~= "" then
            table.insert(sung, index)
        end
    end
    if #sung == 0 then
        return nil
    end
    if #sung == 1 then
        local only = string.gsub(lines[sung[1]].text, "%s", "")
        if only == INSTRUMENTAL then
            return { instrumental = true }
        elseif only == NO_LYRICS then
            return nil
        end
    end
    local original = {}
    for _, index in sung do
        table.insert(original, lines[index].converted)
    end
    local texts = { { text = table.concat(original, "\n") } }
    local extra = if worded(tags.language) then companions(tags.language) else {}
    -- A translation or reading at each sung line's time.
    local function timed(by_line)
        local kept = {}
        for _, index in sung do
            local text = by_line[index]
            if worded(text) then
                table.insert(kept, "[" .. time(lines[index].start) .. "]" .. text)
            end
        end
        return if #kept > 0 then table.concat(kept, "\n") else nil
    end
    local translation = extra[1] and timed(extra[1])
    if translation then
        table.insert(texts, { role = "translation", language = "zh", text = translation })
    end
    local reading = extra[0] and timed(extra[0])
    if reading then
        table.insert(texts, { role = "pronunciation", text = reading })
    end
    return { texts = texts }
end

return {
    lyrics_search = function(song)
        local asked = {}
        if worded(song.artist) then
            table.insert(asked, trimmed(song.artist))
        end
        if worded(song.title) then
            table.insert(asked, trimmed(song.title))
        end
        if #asked == 0 then
            return {}
        end
        local answer = get(SEARCH, {
            format = "json",
            keyword = table.concat(asked, " "),
            page = "1",
            pagesize = "10",
            showtype = "1",
        })
        local songs = type(answer.data) == "table" and answer.data.info
        local found = {}
        for _, entry in if type(songs) == "table" then songs else {} do
            if type(entry) == "table" and worded(entry.hash) then
                local artists = {}
                for _, artist in string.split(named(entry.singername), "、") do
                    if worded(artist) then
                        table.insert(artists, trimmed(artist))
                    end
                end
                local seconds = if type(entry.duration) == "number" then entry.duration else nil
                table.insert(found, {
                    -- What its lyrics are found by: the recording's hash and length.
                    id = entry.hash .. ":" .. (if seconds then string.format("%d", seconds * 1000) else ""),
                    title = named(entry.songname),
                    artist = table.concat(artists, ", "),
                    album = named(entry.album_name),
                    duration = seconds,
                })
            end
        end
        return found
    end,

    lyrics_fetch = function(id)
        local hash, millis = string.match(id, "^([^:]+):(.*)$")
        if not hash then
            return nil
        end
        local query = { ver = "1", man = "yes", client = "mobi", hash = hash }
        if millis ~= "" then
            query.duration = millis
        end
        local answer = get(CANDIDATES, query)
        local candidates = if type(answer.candidates) == "table" then answer.candidates else {}
        -- The lyrics Kugou proposes for the song, else its first.
        local chosen = candidates[1]
        for _, candidate in candidates do
            if type(candidate) == "table" and candidate.id == answer.proposal then
                chosen = candidate
                break
            end
        end
        if type(chosen) ~= "table" or not worded(chosen.id) or not worded(chosen.accesskey) then
            return nil
        end
        local download = get(DOWNLOAD, {
            ver = "1",
            client = "pc",
            id = chosen.id,
            accesskey = chosen.accesskey,
            fmt = "krc",
            charset = "utf8",
        })
        if not worded(download.content) then
            return nil
        end
        return krc_texts(krc_text(download.content))
    end,
}
