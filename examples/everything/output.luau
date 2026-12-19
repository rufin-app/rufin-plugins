-- place = "output": renderers in the output pickers, beside the ones on the network. Rufin
-- keeps the queue and serves the audio; the plugin tells the renderer to load an address.
-- `outputs()` names the renderers there are now, `{ id, name, address }`, `address` being the
-- renderer's host:port so Rufin serves from a network that reaches it. `load`, `play`,
-- `pause`, `stop`, `seek` and `volume` drive one, and `status` says how it is.
--
-- This pretend speaker plays nothing: it logs what it was asked, and its position runs on the
-- clock. A real one speaks the renderer's protocol, through rufin.http or rufin.socket.
--
-- Calls: rufin.settings.get, rufin.log.info, rufin.time.now

local speaker = { state = "idle", volume = 1, position = 0, since = nil, media = nil }

local function position()
    if speaker.since ~= nil then return speaker.position + rufin.time.now() - speaker.since end
    return speaker.position
end

local output = {}

function output.outputs()
    if not rufin.settings.get("pretend") then return {} end
    return { { id = "pretend", name = "Pretend speaker", address = "127.0.0.1:9" } }
end

function output.load(media)
    rufin.log.info({ load = media.url, type = media.content_type, title = media.title })
    -- Loading starts it playing, from `start`.
    speaker.media, speaker.position, speaker.since, speaker.state = media, media.start or 0, rufin.time.now(), "playing"
end

function output.play(_output)
    if speaker.since == nil then speaker.since = rufin.time.now() end
    speaker.state = "playing"
end

function output.pause(_output)
    speaker.position, speaker.since, speaker.state = position(), nil, "paused"
end

function output.stop(_output)
    speaker.media, speaker.position, speaker.since, speaker.state = nil, 0, nil, "idle"
end

function output.seek(seek)
    speaker.position = seek.position
    if speaker.since ~= nil then speaker.since = rufin.time.now() end
end

function output.volume(volume)
    speaker.volume = volume.volume
end

function output.status(_output)
    return {
        state = speaker.state,
        position = position(),
        volume = speaker.volume,
        url = speaker.media and speaker.media.url,
    }
end

return output
