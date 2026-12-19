-- place = "search": `search(query)` answers rows for Search, each with a `title` and, as it
-- has them, a `subtitle`, a `picture` and a `duration` in seconds. A row's `actions` each name
-- a function of the script by `call`; the first runs when the row is chosen, and each gets the
-- row as the script answered it, its own fields included.
--
-- What an action answers: words, which the client shows, or `{ notice, open, copy }`.
--
-- Calls: rufin.library.list, rufin.playback.queue, rufin.playback.next, rufin.playback.play,
-- rufin.library.add_station, rufin.text.translate

local catalog = require("catalog")
local tr = rufin.text.translate

local search = {}

function search.search(query)
    if not catalog.answers("search") then return {} end
    local rows = {}
    for _, track in catalog.tracks do
        local artist = catalog.artist_of(track)
        if catalog.matches(track.title, query) or catalog.matches(artist.name, query) then
            table.insert(rows, {
                title = track.title,
                subtitle = artist.name,
                picture = artist.picture,
                duration = track.duration,
                actions = {
                    { title = tr("Play"), call = "play_found" },
                    { title = tr("Add to my stations"), call = "add_found_station" },
                    { title = tr("Copy its address"), call = "copy_found_address" },
                    { title = tr("Open on Commons"), call = "open_found_page" },
                },
                -- The row's own fields, which its actions get back.
                track = track.id,
            })
        end
    end
    return rows
end

-- Plays the recording from the library: the music service's track. rufin.library.list reads the
-- library the person chose, so Example has to be that.
function search.play_found(row)
    local track = catalog.track(row.track)
    local page = rufin.library.list({ kind = "tracks", query = track.title, limit = 20 })
    for _, found in page.rows do
        if found.kind == "track" and found.title == track.title then
            rufin.playback.queue({ tracks = found.id, placement = "next" })
            rufin.playback.next()
            rufin.playback.play()
            return nil
        end
    end
    return tr("Choose Example as your library first.")
end

function search.add_found_station(row)
    local track = catalog.track(row.track)
    rufin.library.add_station({
        name = track.title,
        url = catalog.address(track).url,
        homepage = catalog.page(track),
        picture = catalog.artist_of(track).picture,
    })
    return { notice = tr("Added to your stations.") }
end

function search.copy_found_address(row)
    return { copy = catalog.address(catalog.track(row.track)).url }
end

function search.open_found_page(row)
    return { open = catalog.page(catalog.track(row.track)) }
end

return search
