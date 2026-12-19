-- The example's music, shared by its places: public-domain recordings from Wikimedia Commons,
-- served beside Rufin's plugin catalog.
-- Another file loads it with `require("catalog")`; it loads once and is shared.

local MEDIA = "https://rufin-app.github.io/rufin-plugins/media/"

local catalog = {}

catalog.artists = {
    {
        id = "debussy",
        name = "Claude Debussy",
        picture = MEDIA .. "debussy.jpg",
        similar = { { name = "Maurice Ravel", closeness = 0.9 }, { name = "Erik Satie", closeness = 0.8 } },
    },
    {
        id = "chopin",
        name = "Frédéric Chopin",
        picture = MEDIA .. "chopin.jpg",
        similar = { { name = "Franz Liszt", closeness = 0.9 }, { name = "Robert Schumann", closeness = 0.8 } },
    },
}

catalog.albums = {
    { id = "bergamasque", title = "Suite bergamasque", artist = "debussy", year = 1905 },
    { id = "nocturnes", title = "Nocturnes, Op. 9", artist = "chopin", year = 1832 },
}

-- `file` is the recording's name beside the catalog and on the person's own copy; `commons` its
-- page on Wikimedia Commons.
catalog.tracks = {
    {
        id = "clair-de-lune",
        title = "Clair de lune",
        album = "bergamasque",
        track = 3,
        duration = 304,
        file = "clair-de-lune.opus",
        commons = "Clair_de_lune_(Claude_Debussy)_Suite_bergamasque.ogg",
    },
    {
        id = "clair-de-lune-solo",
        title = "Clair de lune (piano solo)",
        album = "bergamasque",
        disc = 2,
        track = 3,
        duration = 276,
        file = "clair-de-lune-solo.opus",
        commons = "Clair_de_Lune_by_Claude_Debussy_(1905,_piano_solo).opus",
    },
    {
        id = "nocturne",
        title = "Nocturne in E-flat major, Op. 9 No. 2",
        album = "nocturnes",
        track = 2,
        duration = 271,
        file = "nocturne.opus",
        commons = "Nocturne_in_E_flat_major,_Op._9_no._2.mp3",
    },
}

catalog.MEDIA = MEDIA

local function find(list, id)
    for _, item in list do
        if item.id == id then return item end
    end
    return nil
end

function catalog.artist(id) return find(catalog.artists, id) end
function catalog.album(id) return find(catalog.albums, id) end
function catalog.track(id) return find(catalog.tracks, id) end

function catalog.artist_of(track)
    return catalog.artist(catalog.album(track.album).artist)
end

-- The artist, album or track named so, letters' case aside.
local function same(a, b)
    return a ~= nil and b ~= nil and string.lower(a) == string.lower(b)
end
catalog.same = same

function catalog.artist_named(name)
    for _, artist in catalog.artists do
        if same(artist.name, name) then return artist end
    end
    return nil
end

function catalog.album_named(title)
    for _, album in catalog.albums do
        if same(album.title, title) then return album end
    end
    return nil
end

function catalog.track_named(title)
    for _, track in catalog.tracks do
        if same(track.title, title) then return track end
    end
    return nil
end

-- Whether `text` holds what the person typed.
function catalog.matches(text, query)
    return string.find(string.lower(text), string.lower(query), 1, true) ~= nil
end

-- Where a recording streams from: the person's own copy when they entered one, with their
-- password and headers, else the catalog's.
function catalog.address(track)
    local server = rufin.settings.get("server")
    if server == nil or server == "" then
        return { url = MEDIA .. track.file }
    end
    local headers = {}
    for _, pair in rufin.settings.get("headers") do
        headers[pair.name] = pair.value
    end
    local password = rufin.settings.get("password")
    if password ~= nil and password ~= "" then
        headers.Authorization = "Basic " .. rufin.text.base64("listener:" .. password)
    end
    return { url = string.gsub(server, "/+$", "") .. "/" .. track.file, headers = headers }
end

-- The address of the recording's page on Commons.
function catalog.page(track)
    return "https://commons.wikimedia.org/wiki/File:" .. track.commons
end

-- Whether the person left the example answering in `place` (the `places` setting).
function catalog.answers(place)
    for _, entry in rufin.settings.get("places") do
        if entry.value == place then return entry.on end
    end
    return true
end

return catalog
