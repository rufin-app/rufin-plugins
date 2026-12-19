-- place = "similar-artists": `similar_artists({ name, musicbrainz_id })` answers artists like
-- one, closest first, for Radio and Auto DJ.
-- place = "tag-lookup": in the review that looks up a track's, album's or artist's tags,
-- `tag_search({ kind, values, query })` answers candidates, and `tag_lookup({ kind, id,
-- values })` the fields of the one chosen, by the editor's names for them.
--
-- Calls: rufin.settings.get

local catalog = require("catalog")

local metadata = {}

function metadata.similar_artists(asked)
    local artist = catalog.artist_named(asked.name)
    if artist == nil then return {} end
    local similar = {}
    for _, other in catalog.artists do
        if other ~= artist then table.insert(similar, { name = other.name, closeness = 0.5 }) end
    end
    -- `closeness` runs from 0 to 1; left out, it follows from the place in the answer.
    for _, other in artist.similar do table.insert(similar, 1, other) end
    table.sort(similar, function(a, b) return a.closeness > b.closeness end)
    return similar
end

-- What the review is about: `values` are the fields as they stand, `query` what the person
-- typed to look for.
function metadata.tag_search(search)
    local candidates = {}
    local wanted = if search.query ~= "" then search.query else (search.values.title or search.values.album or "")
    if search.kind == "track" then
        for _, track in catalog.tracks do
            if catalog.matches(track.title, wanted) then
                table.insert(candidates, { id = track.id, title = track.title, detail = catalog.artist_of(track).name })
            end
        end
    elseif search.kind == "album" then
        for _, album in catalog.albums do
            if catalog.matches(album.title, wanted) then
                table.insert(candidates, { id = album.id, title = album.title, detail = tostring(album.year) })
            end
        end
    else
        wanted = if search.query ~= "" then search.query else (search.values.artist or "")
        for _, artist in catalog.artists do
            if catalog.matches(artist.name, wanted) then
                table.insert(candidates, { id = artist.id, title = artist.name })
            end
        end
    end
    return candidates
end

-- The fields of the candidate chosen. A number is written as it is.
function metadata.tag_lookup(lookup)
    local genre = table.concat(rufin.settings.get("genres"), "; ")
    if lookup.kind == "track" then
        local track = catalog.track(lookup.id)
        local album = catalog.album(track.album)
        local artist = catalog.artist(album.artist)
        return {
            title = track.title,
            artist = artist.name,
            album = album.title,
            album_artist = artist.name,
            year = album.year,
            track_number = track.track,
            disc_number = track.disc or 1,
            genre = genre,
        }
    elseif lookup.kind == "album" then
        local album = catalog.album(lookup.id)
        return { album = album.title, album_artist = catalog.artist(album.artist).name, year = album.year, genre = genre }
    end
    return { artist = catalog.artist(lookup.id).name }
end

return metadata
