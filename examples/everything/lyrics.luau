-- place = "lyrics": a lyrics provider in Rufin's provider order.
-- `lyrics_search({ artist, title })` answers what it found, with the lyrics or without;
-- `lyrics_fetch(id)` is asked for a result that came without them and is not instrumental.
--
-- Debussy named Clair de lune after Paul Verlaine's poem of 1869, so the example answers the
-- poem for it: timed as LRC, `[minutes:seconds.hundredths]` before each line, in French with
-- an English translation beside it.
--
-- Calls: rufin.settings.get (through catalog.answers)

local catalog = require("catalog")

-- Line by line: when it shows, the French and the English.
local POEM = {
    { 12, "Votre âme est un paysage choisi", "Your soul is a chosen landscape" },
    { 20, "Que vont charmant masques et bergamasques", "Charmed by masquers and bergamaskers" },
    { 28, "Jouant du luth et dansant et quasi", "Playing the lute and dancing, and almost" },
    { 36, "Tristes sous leurs déguisements fantasques.", "Sad beneath their fanciful disguises." },
    { 52, "Tout en chantant sur le mode mineur", "All singing in the minor key" },
    { 60, "L'amour vainqueur et la vie opportune", "Of conquering love and fortunate life," },
    { 68, "Ils n'ont pas l'air de croire à leur bonheur", "They do not seem to believe in their happiness" },
    { 76, "Et leur chanson se mêle au clair de lune,", "And their song mingles with the moonlight," },
    { 92, "Au calme clair de lune triste et beau,", "With the calm moonlight, sad and beautiful," },
    { 100, "Qui fait rêver les oiseaux dans les arbres", "That makes the birds dream in the trees" },
    { 108, "Et sangloter d'extase les jets d'eau,", "And the fountains sob with ecstasy," },
    { 116, "Les grands jets d'eau sveltes parmi les marbres.", "The tall slender fountains among the marble." },
}

local function lrc(column)
    local lines = {}
    for _, line in POEM do
        local seconds = line[1]
        table.insert(lines, string.format("[%02d:%05.2f]%s", seconds // 60, seconds % 60, line[column]))
    end
    return table.concat(lines, "\n")
end

local lyrics = {}

-- Answers only for the example's own recordings. A real provider asks its API.
function lyrics.lyrics_search(query)
    if not catalog.answers("lyrics") then return {} end
    local artist = catalog.artist_named(query.artist)
    local track = catalog.track_named(query.title)
    if artist == nil or track == nil then return {} end
    if track.id == "nocturne" then
        -- Instrumental: Rufin says so instead of showing nothing.
        return { { id = track.id, title = track.title, artist = artist.name, instrumental = true } }
    end
    -- Found without its lyrics: Rufin asks `lyrics_fetch` when it shows them. A provider whose
    -- search already has them answers `synced` or `plain` here instead.
    return { { id = "verlaine", title = track.title, artist = artist.name, duration = track.duration } }
end

function lyrics.lyrics_fetch(id)
    if id ~= "verlaine" then return nil end
    return {
        texts = {
            { text = lrc(2), language = "fr" },
            { text = lrc(3), role = "translation", language = "en" },
        },
    }
end

return lyrics
