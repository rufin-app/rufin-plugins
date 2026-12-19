-- `[[action]]` in plugin.toml: entries in a row's menu. Each calls its function with the row:
-- `kind`, `id` and its names, as rufin.d.luau's Row types say. What it answers shows: words, or
-- `{ notice, open, copy }`.
--
-- Calls: rufin.library.list, rufin.library.track, rufin.audio.export, rufin.jobs.start,
-- rufin.jobs.update, rufin.jobs.stopped, rufin.jobs.finish, rufin.playlists.create,
-- rufin.playlists.add, rufin.library.favorite, rufin.library.rate, rufin.playback.queue,
-- rufin.playback.now, rufin.library.pair_video, rufin.settings.get, rufin.log.warn,
-- rufin.text.translate

local tr = rufin.text.translate

-- Words with their `{names}` filled in.
local function say(text, values)
    return (string.gsub(tr(text), "{(%w+)}", function(name) return tostring(values[name]) end))
end

-- Every track of a row, read a page at a time.
local function tracks_of(row)
    if row.kind == "track" then return { row } end
    local tracks, offset = {}, 0
    while true do
        local page = rufin.library.list({ of = row, offset = offset, limit = 200 })
        for _, track in page.rows do table.insert(tracks, track) end
        offset += #page.rows
        if #page.rows == 0 or offset >= page.total then break end
    end
    return tracks
end

local function ids(tracks)
    local list = {}
    for _, track in tracks do table.insert(list, track.id) end
    return list
end

-- A name a memory card takes: none of FAT's reserved characters, no dot or space at the end.
local function named(text)
    text = string.gsub(text or "", '[<>:"/\\|%?%*%c]', "_")
    text = string.gsub(text, "[%. ]+$", "")
    return if text == "" then "_" else text
end

local EXTENSIONS = { opus = "opus", mp3 = "mp3", flac = "flac" }

local actions = {}

-- Encodes the row's tracks into the export folder, showing how far it is on the `progress`
-- job field. Stop on that field ends it early.
function actions.export(row)
    local format = rufin.settings.get("format")
    local naming = rufin.settings.get("naming")
    if naming == "" then naming = "{artist}/{album}/{number} {title}" end
    local tracks = tracks_of(row)
    local job = rufin.jobs.start({ title = tr("Exporting"), fraction = 0 })
    local written, failed = 0, 0
    for place, listed in tracks do
        if rufin.jobs.stopped(job) then break end
        -- A list's row lacks the album artist: the track itself has it.
        local track = rufin.library.track(listed.id) or listed
        rufin.jobs.update({ id = job, detail = track.title, fraction = (place - 1) / #tracks })
        local path = string.gsub(naming, "{(%w+)}", function(name)
            if name == "artist" then return named(track.album_artist or track.artist) end
            if name == "album" then return named(track.album) end
            if name == "number" then return string.format("%02d", track.track_number or 0) end
            if name == "title" then return named(track.title) end
            return nil
        end)
        local done, why = pcall(rufin.audio.export, {
            track = track.id,
            at = "folder",
            path = path .. "." .. EXTENSIONS[format],
            format = format,
            bitrate = if format == "mp3" then rufin.settings.get("bitrate") else nil,
            tags = { album_artist = track.album_artist or track.artist },
        })
        if done then
            written += 1
        else
            failed += 1
            rufin.log.warn(`could not export {track.title}: {why}`)
        end
    end
    rufin.jobs.finish(job)
    if failed > 0 then return say("Exported {written}; {failed} failed", { written = written, failed = failed }) end
    return say("Exported {written}", { written = written })
end

-- Adds the row's tracks to the playlist the `playlist` setting names, or to one it makes.
function actions.add_to_playlist(row)
    local tracks = ids(tracks_of(row))
    local playlist = rufin.settings.get("playlist")
    if playlist == nil then
        local made = rufin.playlists.create({ name = "Example", tracks = tracks })
        if made == nil then return tr("No playlist was made.") end
        return say("Made {name}", { name = made.name })
    end
    local added = rufin.playlists.add({ playlist = playlist, tracks = tracks, skip_duplicates = true })
    return say("Added {count}", { count = added })
end

function actions.favorite_and_rate(row)
    rufin.library.favorite({ row = { kind = row.kind, id = row.id }, on = true })
    if row.kind ~= "artist" then
        rufin.library.rate({ row = { kind = row.kind, id = row.id }, rating = rufin.settings.get("rating") })
    end
    return nil
end

function actions.play_next(row)
    rufin.playback.queue({ tracks = ids(tracks_of(row)), placement = "next" })
    return nil
end

-- Makes what plays now the video of this track: a music video beside its song.
function actions.pair_with_playing(row)
    local now = rufin.playback.now()
    if now.track == nil or now.track.id == nil then return tr("Play the video first.") end
    rufin.library.pair_video({ track = row.id, video = now.track.id })
    return say("{title} plays with this video now", { title = row.title })
end

function actions.copy_name(row)
    return { copy = row.name }
end

return actions
