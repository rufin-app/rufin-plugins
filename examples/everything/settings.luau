-- Functions the settings on the plugin's page name in plugin.toml: a label's and a choice's
-- `from`, asked when the page opens and again after rufin.settings.refresh(), and a button's
-- `action`, which answers as a row action does. And the timer that says what was heard.
--
-- Calls: rufin.storage.get, rufin.storage.set, rufin.library.list, rufin.library.sources,
-- rufin.library.refresh, rufin.settings.get, rufin.files.read, rufin.hash.sha256,
-- rufin.time.parts, rufin.notice.show, rufin.playback.previous, rufin.playback.pause,
-- rufin.playback.next, rufin.playback.seek, rufin.text.translate

local tr = rufin.text.translate

local function say(text, values)
    return (string.gsub(tr(text), "{(%w+)}", function(name) return tostring(values[name]) end))
end

local settings = {}

-- The `heard` label's words.
function settings.heard_words()
    local listens = rufin.storage.get("listens") or 0
    local last = rufin.storage.get("last_title")
    if last == nil then return say("{count} listens", { count = listens }) end
    return say("{count} listens; last {title}", { count = listens, title = last })
end

-- The `source` choice's list: the sources the person added.
function settings.source_choices()
    local choices = {}
    for _, source in rufin.library.sources() do
        table.insert(choices, { value = source.id, label = source.name })
    end
    return choices
end

-- The `read_again` button.
function settings.read_again()
    local source = rufin.settings.get("source")
    if source == "" then return tr("Choose a source first.") end
    rufin.library.refresh(source)
    return { notice = tr("Reading it again.") }
end

-- The `look` button: reads the file the `picked` setting holds.
function settings.look_at_file()
    local done, bytes = pcall(rufin.files.read, { at = "picked" })
    if not done then return tr("Pick a file first.") end
    return { notice = say("{size} bytes", { size = #bytes }), copy = rufin.hash.sha256(bytes) }
end

-- `[[timer]]` every fifteen minutes: once a day, after the `summary_at` time, says how many
-- listens there were since it last did, and the latest in the history.
function settings.say_what_i_heard(_timer)
    local now = rufin.time.parts({ ["local"] = true })
    local hour, minute = string.match(rufin.settings.get("summary_at"), "(%d+):(%d+)")
    if now.hour * 60 + now.minute < tonumber(hour) * 60 + tonumber(minute) then return end
    local today = string.format("%04d-%02d-%02d", now.year, now.month, now.day)
    if rufin.storage.get("summary_day") == today then return end
    rufin.storage.set({ key = "summary_day", value = today })
    local listens = rufin.storage.get("listens") or 0
    local since = listens - (rufin.storage.get("summary_listens") or 0)
    rufin.storage.set({ key = "summary_listens", value = listens })
    local latest = rufin.library.list({ kind = "history", limit = 1 }).rows[1]
    if latest == nil then return end
    rufin.notice.show(say("{count} listens since the last summary; the latest: {title}", {
        count = since,
        title = latest.title,
    }))
end

-- The `Playback` buttons. Each playback call needs `access.playback`.
function settings.previous() rufin.playback.previous() end
function settings.pause() rufin.playback.pause() end
function settings.next() rufin.playback.next() end
function settings.from_the_start() rufin.playback.seek(0) end

return settings
