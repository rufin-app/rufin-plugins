-- place = "scrobbler": a scrobbler, as Rufin's own are. `scrobble(listens)` gets the listens
-- that count, oldest first. It answers nothing when it took them all, or which it put off, or
-- why it took none and what Rufin does then: `retry` later, wait for a `sign-in`, or `drop`
-- them. `scrobble_now_playing(track)`, which a scrobbler may leave out, is told what plays.
--
-- This one keeps a journal of the last fifty listens on the device instead of sending them to a
-- site.
--
-- Calls: rufin.storage.get, rufin.storage.set, rufin.settings.get, rufin.log.info,
-- rufin.text.translate

local tr = rufin.text.translate

local scrobbler = {}

function scrobbler.scrobble(listens)
    if rufin.settings.get("pause_journal") then
        return { failed = { ["then"] = "retry", reason = tr("The journal is paused") } }
    end
    local journal = rufin.storage.get("journal") or {}
    -- A site that takes only some answers `{ put_off = { 2, 3 } }`, their places in `listens`,
    -- and Rufin hands those again later.
    local least = rufin.settings.get("least")
    for _, listen in listens do
        -- A listen shorter than the setting is taken and not kept.
        if listen.duration >= least then
            table.insert(journal, { title = listen.title, artist = listen.artist, at = listen.started_at })
        end
    end
    while #journal > 50 do table.remove(journal, 1) end
    rufin.storage.set({ key = "journal", value = journal })
    return nil
end

function scrobbler.scrobble_now_playing(track)
    rufin.log.info(`now playing {track.artist} - {track.title}`)
end

-- A timer's function (`[[timer]]` in plugin.toml): once a week, only listens of the last thirty
-- days stay.
function scrobbler.tidy_journal(timer)
    local kept = {}
    for _, listen in rufin.storage.get("journal") or {} do
        if listen.at > timer.due - 30 * 24 * 3600 then table.insert(kept, listen) end
    end
    rufin.storage.set({ key = "journal", value = kept })
end

return scrobbler
