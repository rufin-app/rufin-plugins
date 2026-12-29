-- Auto Album Rating: rates each album with the average of its track ratings.
-- Ratings go from 1 to 10 (half stars).

local LOG_FILE = "auto-album-rating-errors.txt"
local LOG_LINES = 500

local t = rufin.text.translate

-- Reads every row of a list, one window at a time.
local function read_all(request)
    local rows, offset = {}, 0
    repeat
        request.offset, request.limit = offset, 256
        local page = rufin.library.list(request)
        for _, row in ipairs(page.rows) do
            table.insert(rows, row)
        end
        offset = offset + #page.rows
    until #page.rows == 0 or offset >= page.total
    return rows
end

-- Average rounded to a half star; nil when no track is rated.
local function average(album)
    local sum, count = 0, 0
    for _, track in ipairs(read_all({ of = album })) do
        if type(track.rating) == "number" and track.rating > 0 then
            sum = sum + track.rating
            count = count + 1
        end
    end
    if count == 0 then
        return nil
    end
    -- No decimal literals: under a locale with a decimal comma (French...), Luau
    -- fails to load them ("Malformed number").
    return (2 * sum + count) // (2 * count)
end

-- `written` remembers the ratings set by the plugin, so that yours are kept.
local function rate(album, written)
    local current = type(album.rating) == "number" and album.rating > 0 and album.rating or nil
    local ours = current == nil or current == written[album.id]
    if not ours and not rufin.settings.get("replace_manual") then
        return "manual"
    end

    local rating = average(album)
    -- With no rated track, only a rating set by the plugin is removed.
    if rating == nil and (current == nil or current ~= written[album.id]) then
        return "unchanged"
    end

    if rating ~= current then
        rufin.library.rate({ row = album, rating = rating })
    end
    written[album.id] = rating
    return rating ~= current and "updated" or "unchanged"
end

local function save_log(lines)
    while #lines > LOG_LINES do
        table.remove(lines, 1)
    end
    rufin.storage.set({ key = "log", value = lines })

    local folder = rufin.settings.get("log_folder")
    if type(folder) == "string" and folder ~= "" then
        local ok, problem = pcall(rufin.files.write,
            { at = "log_folder", path = LOG_FILE }, table.concat(lines, "\n") .. "\n")
        if not ok then
            rufin.log.warn("Cannot write the log file: " .. tostring(problem))
        end
    end
end

local function log_errors(errors)
    if #errors == 0 then
        return
    end
    local lines = rufin.storage.get("log") or {}
    for _, line in ipairs(errors) do
        rufin.log.warn(line)
        table.insert(lines, line)
    end
    save_log(lines)
end

-- One album failing does not stop the others.
local function process(albums)
    local written = rufin.storage.get("written") or {}
    local totals = { updated = 0, unchanged = 0, manual = 0 }
    local errors = {}
    for _, album in ipairs(albums) do
        local ok, result = pcall(rate, album, written)
        if ok then
            totals[result] = totals[result] + 1
        else
            table.insert(errors, string.format("%s | %s - %s | %s",
                rufin.time.format(),
                tostring(album.artist), tostring(album.title), tostring(result)))
        end
    end
    rufin.storage.set({ key = "written", value = written })
    log_errors(errors)
    return string.format(t("%d updated, %d unchanged, %d manual kept, %d errors"),
        totals.updated, totals.unchanged, totals.manual, #errors)
end

-- A track does not give its album's id: search by title,
-- then keep the album that holds this track.
local function album_of(id)
    local track = rufin.library.track(id)
    if track == nil or track.album == "" then
        return nil
    end
    for _, album in ipairs(read_all({ kind = "albums", query = track.album })) do
        if album.title == track.album then
            for _, row in ipairs(read_all({ of = album })) do
                if row.id == id then
                    return album
                end
            end
        end
    end
    return nil
end

local function favorite_changed(change)
    -- Album and artist changes (including the plugin's own) are ignored.
    if change.kind ~= "track" then
        return
    end
    local ok, album = pcall(album_of, change.id)
    if not ok then
        log_errors({ string.format("%s | track %s | %s",
            rufin.time.format(), change.id, tostring(album)) })
    elseif album then
        process({ album })
    end
end

-- The full list is read first, so that sorting by rating cannot shift it midway.
-- Each full run adds a summary line, so the log file exists even without errors.
local function rate_all()
    local summary = process(read_all({ kind = "albums" }))
    local lines = rufin.storage.get("log") or {}
    table.insert(lines, rufin.time.format() .. " | " .. summary)
    save_log(lines)
    return summary
end

local function copy_log()
    local lines = rufin.storage.get("log") or {}
    if #lines == 0 then
        return t("The error log is empty")
    end
    return { copy = table.concat(lines, "\n"), notice = t("Error log copied") }
end

return {
    rate_album = function(album) return process({ album }) end,
    rate_all = rate_all,
    favorite_changed = favorite_changed,
    copy_log = copy_log,
}
