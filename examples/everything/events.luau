-- Places that are told what happens, and answer nothing:
-- place = "now-playing": `now_playing(track)` whenever what plays changes; nil when nothing does.
-- place = "listens": `listened(listen)` for every listen Rufin records.
-- place = "favorites": `favorite_changed({ kind, id, favorite, rating })`.
-- place = "library": `library_changed()`, as after a source was read.
-- place = "downloads": `download_changed({ id, downloaded })`.
--
-- Calls: rufin.storage.get, rufin.storage.set, rufin.settings.refresh, rufin.log.info,
-- rufin.library.track, rufin.notice.show, rufin.text.translate

local tr = rufin.text.translate

local events = {}

function events.now_playing(track)
    if track ~= nil then
        rufin.storage.set({ key = "last_title", value = track.title })
        -- The `heard` label answers from what was kept: its page asks it again.
        rufin.settings.refresh()
    end
end

function events.listened(listen)
    rufin.storage.set({ key = "listens", value = (rufin.storage.get("listens") or 0) + 1 })
    rufin.log.info({ listened = listen.title, seconds = listen.listened, skipped = listen.skipped })
end

function events.favorite_changed(change)
    rufin.log.info(`{change.kind} {change.id}: favorite {change.favorite}, rating {change.rating or "none"}`)
end

function events.library_changed()
    rufin.log.info("the library changed")
end

function events.download_changed(change)
    if not change.downloaded then return end
    local track = rufin.library.track(change.id)
    if track ~= nil then
        -- gsub answers two values: the parentheses keep the first.
        rufin.notice.show((string.gsub(tr("Downloaded {title}"), "{title}", track.title)))
    end
end

return events
