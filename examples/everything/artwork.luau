-- place = "covers": `cover(query)` answers where an album's cover is, or the cover of a song a
-- radio stream announces, when sources and files have none.
-- place = "artist-images": `artist_image(query)` answers where an artist's portrait is.
-- Each answers `{ url }`, an address the plugin may reach, or nothing.
--
-- These recordings have no covers, so both answer the composer's portrait.
--
-- Calls: rufin.settings.get (through catalog.answers)

local catalog = require("catalog")

local artwork = {}

function artwork.cover(query)
    if not catalog.answers("covers") then return nil end
    local artist = catalog.artist_named(query.artist)
    if artist == nil then return nil end
    if query.kind == "album" and catalog.album_named(query.album) == nil then return nil end
    if query.kind == "song" and catalog.track_named(query.title) == nil then return nil end
    return { url = artist.picture }
end

function artwork.artist_image(query)
    if not catalog.answers("covers") then return nil end
    local artist = catalog.artist_named(query.name)
    if artist == nil then return nil end
    return { url = artist.picture }
end

return artwork
