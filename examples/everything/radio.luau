-- place = "stations": `stations()` answers a section of the Radio page, under the plugin's
-- name. Rufin asks once each time the plugin starts, and again after rufin.settings.refresh().
-- place = "station-search": `station_search(name)` answers stations for Add Station.
--
-- A real plugin lists streams. Here each recording stands in for one.
--
-- Calls: rufin.settings.get (through catalog.answers and catalog.address)

local catalog = require("catalog")

local function station(track)
    local artist = catalog.artist_of(track)
    return {
        id = track.id,
        name = track.title,
        url = catalog.address(track).url,
        homepage = catalog.page(track),
        picture = artist.picture,
        genres = { "Classical" },
        description = artist.name,
    }
end

local radio = {}

function radio.stations()
    if not catalog.answers("stations") then return {} end
    local stations = {}
    for _, track in catalog.tracks do table.insert(stations, station(track)) end
    return stations
end

function radio.station_search(name)
    local found = {}
    for _, track in catalog.tracks do
        local artist = catalog.artist_of(track)
        if catalog.matches(track.title, name) or catalog.matches(artist.name, name) then
            table.insert(found, {
                name = track.title,
                stream_url = catalog.address(track).url,
                homepage = catalog.page(track),
                tags = { "classical", "piano" },
                logo = artist.picture,
            })
        end
    end
    return found
end

return radio
