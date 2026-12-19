-- place = "service": a music service, which Add Source offers under the plugin's name.
-- Rufin lists the person's library on it with `library`, finds the rest with `find`, opens an
-- album or artist with `album` and `artist`, plays a track from what `stream` answers, and
-- tells `favorite` and asks `lyrics` where the script has them.
--
-- Calls: rufin.storage.get, rufin.storage.set, rufin.settings.get (through catalog.address)

local catalog = require("catalog")

local function credit(artist)
    return { id = artist.id, name = artist.name }
end

local function favorite(kind, id)
    return rufin.storage.get("favorite:" .. kind .. ":" .. id) == true
end

local function album_row(album)
    local artist = catalog.artist(album.artist)
    return {
        id = album.id,
        title = album.title,
        artists = { credit(artist) },
        year = album.year,
        genres = { "Classical" },
        cover = artist.picture,
        favorite = favorite("album", album.id),
    }
end

local function artist_row(artist)
    return {
        id = artist.id,
        name = artist.name,
        cover = artist.picture,
        favorite = favorite("artist", artist.id),
    }
end

local function track_row(track)
    local album = catalog.album(track.album)
    local artist = catalog.artist(album.artist)
    return {
        id = track.id,
        title = track.title,
        artists = { credit(artist) },
        album = { id = album.id, name = album.title },
        album_artists = { credit(artist) },
        duration = track.duration,
        track = track.track,
        disc = track.disc or 1,
        year = album.year,
        genres = { "Classical" },
        cover = artist.picture,
        favorite = favorite("track", track.id),
    }
end

local function all(list, row)
    local rows = {}
    for _, item in list do table.insert(rows, row(item)) end
    return rows
end

-- The rows of `list` whose names hold `query`, from `offset`, at most `limit`; and whether
-- there are more.
local function found(list, name, row, query, offset, limit)
    if offset == nil then return nil, false end
    local rows, seen = {}, 0
    for _, item in list do
        if catalog.matches(item[name], query) then
            seen += 1
            if seen > offset and #rows < limit then table.insert(rows, row(item)) end
        end
    end
    return rows, seen > offset + #rows
end

local service = {}

-- The person's library, a page at a time: `cursor` is where the next page starts, none on the
-- last. This one fits on one page; a real service pages through its own API.
function service.library(_page)
    return {
        tracks = all(catalog.tracks, track_row),
        albums = all(catalog.albums, album_row),
        artists = all(catalog.artists, artist_row),
        playlists = {
            {
                id = "evening",
                name = "Evening",
                cover = catalog.artists[1].picture,
                tracks = { track_row(catalog.tracks[1]), track_row(catalog.tracks[3]) },
            },
        },
    }
end

-- What Search finds on the service; `tracks`, `albums` and `artists` are the offsets to answer
-- from, each left out for a kind not asked for.
function service.find(query)
    local tracks, more_tracks = found(catalog.tracks, "title", track_row, query.query, query.tracks, query.limit)
    local albums, more_albums = found(catalog.albums, "title", album_row, query.query, query.albums, query.limit)
    local artists, more_artists = found(catalog.artists, "name", artist_row, query.query, query.artists, query.limit)
    return {
        tracks = tracks,
        albums = albums,
        artists = artists,
        more = { tracks = more_tracks, albums = more_albums, artists = more_artists },
    }
end

function service.album(id)
    local album = catalog.album(id)
    if album == nil then return nil end
    local tracks = {}
    for _, track in catalog.tracks do
        if track.album == id then table.insert(tracks, track_row(track)) end
    end
    return { albums = { album_row(album) }, tracks = tracks }
end

function service.artist(id)
    local artist = catalog.artist(id)
    if artist == nil then return nil end
    local albums = {}
    for _, album in catalog.albums do
        if album.artist == id then table.insert(albums, album_row(album)) end
    end
    return { artists = { artist_row(artist) }, albums = albums }
end

-- Where a track's audio is. An address without headers goes to the player as it is; with
-- headers, Rufin fetches it and hands the player the bytes.
function service.stream(id)
    local track = catalog.track(id)
    if track == nil then return nil end
    return catalog.address(track)
end

-- The person made something a favorite in Rufin, or no longer. A real service tells its API.
function service.favorite(change)
    rufin.storage.set({ key = "favorite:" .. change.kind .. ":" .. change.id, value = change.favorite or nil })
end

-- A track's own lyrics, which Rufin takes as the source's, ahead of the lyrics providers.
-- These pieces have no words; the nocturne says so.
function service.lyrics(id)
    if id == "nocturne" then
        return { instrumental = true }
    end
    return nil
end

return service
