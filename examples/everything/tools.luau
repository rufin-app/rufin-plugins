-- The helper calls a script has besides Rufin's own: text, hashes, time, XML, HTML, zlib, AES,
-- JSON, HTTP and sockets. The `try` button runs each and says whether it answered as it should;
-- the `download` button fetches the recordings into the export folder.
--
-- Calls: rufin.text.url_encode, rufin.text.base64, rufin.text.from_base64, rufin.text.find,
-- rufin.text.find_all, rufin.text.replace, rufin.hash.sha256, rufin.hash.md5,
-- rufin.hash.hmac_sha256, rufin.random.bytes, rufin.time.now, rufin.time.parse,
-- rufin.time.format, rufin.time.parts, rufin.xml.parse, rufin.html.select, rufin.zlib.deflate,
-- rufin.zlib.inflate, rufin.zlib.gzip, rufin.zlib.gunzip, rufin.aes.encrypt, rufin.aes.decrypt,
-- rufin.json.encode, rufin.json.decode, rufin.http.request, rufin.http.fetch, rufin.socket.open,
-- rufin.socket.send, rufin.socket.receive, rufin.socket.close, rufin.jobs.start,
-- rufin.jobs.update, rufin.jobs.stopped, rufin.jobs.finish, rufin.files.make_folder,
-- rufin.log.warn, rufin.text.translate

local catalog = require("catalog")
local tr = rufin.text.translate

local function say(text, values)
    return (string.gsub(tr(text), "{(%w+)}", function(name) return tostring(values[name]) end))
end

-- Each check: what it tries, and a function that answers true when the call answered right.
local CHECKS = {
    { "url_encode", function() return rufin.text.url_encode("a b/c") == "a%20b%2Fc" end },
    { "base64", function()
        return rufin.text.base64("Rufin") == "UnVmaW4=" and rufin.text.from_base64("UnVmaW4=") == "Rufin"
    end },
    { "find", function()
        local found = rufin.text.find({ pattern = "(?<minutes>\\d+):(\\d+)", text = "at 4:33" })
        return found ~= nil and found.groups.minutes == "4" and found.groups["2"] == "33" and found.start == 4
    end },
    { "find_all", function() return #rufin.text.find_all({ pattern = "o", text = "nocturne opus" }) == 2 end },
    { "replace", function()
        return rufin.text.replace({ pattern = "(\\w+) (\\w+)", text = "Claude Debussy", with = "$2, $1" }) == "Debussy, Claude"
    end },
    { "sha256", function()
        return rufin.hash.sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    end },
    { "md5", function() return rufin.hash.md5("abc") == "900150983cd24fb0d6963f7d28e17f72" end },
    { "hmac_sha256", function()
        return rufin.hash.hmac_sha256({ key = "key", text = "The quick brown fox jumps over the lazy dog" })
            == "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8"
    end },
    { "random", function() return #rufin.random.bytes(32) == 32 end },
    { "time", function()
        local at = rufin.time.parse("1905-01-01T12:30:00Z")
        local parts = rufin.time.parts({ at = at })
        return rufin.time.now() > at and parts.year == 1905 and parts.hour == 12
            and rufin.time.format({ at = at, format = "[year]-[month]-[day]" }) == "1905-01-01"
    end },
    { "xml", function()
        local root = rufin.xml.parse("<album year='1905'><track>Clair de lune</track></album>")
        return root.name == "album" and root.attributes.year == "1905" and root.children[1].text == "Clair de lune"
    end },
    { "html", function()
        local found = rufin.html.select({ html = "<ul><li class=on>Debussy</li><li>Chopin</li></ul>", select = "li.on" })
        return #found == 1 and found[1].text == "Debussy"
    end },
    { "zlib", function()
        local text = string.rep("moonlight ", 50)
        return rufin.zlib.inflate(rufin.zlib.deflate(text)) == text
            and rufin.zlib.inflate({ raw = true }, rufin.zlib.deflate({ raw = true }, text)) == text
            and rufin.zlib.gunzip(rufin.zlib.gzip(text)) == text
    end },
    { "aes", function()
        local cbc = { key = "0123456789abcdef", iv = "fedcba9876543210" }
        local ctr = { key = "0123456789abcdef", iv = "fedcba9876543210", mode = "ctr" }
        return rufin.aes.decrypt(cbc, rufin.aes.encrypt(cbc, "Clair de lune")) == "Clair de lune"
            and rufin.aes.decrypt(ctr, rufin.aes.encrypt(ctr, "Nocturne")) == "Nocturne"
    end },
    { "json", function()
        local value = rufin.json.decode(rufin.json.encode({ title = "Nocturne", opus = 9 }))
        return value.title == "Nocturne" and value.opus == 9
    end },
    { "http", function()
        local answer = rufin.http.request({
            url = "https://rufin-app.github.io/rufin-plugins/index.json",
            query = { from = "example" },
            timeout = 20,
        })
        return answer.status == 200 and rufin.json.decode(answer.body).plugins ~= nil
    end },
    { "socket", function()
        -- A plain connection speaking HTTP by hand, to a site the plugin may reach.
        local socket = rufin.socket.open({ url = "tcp://rufin-app.github.io:80" })
        rufin.socket.send({ id = socket, text = "HEAD / HTTP/1.1\r\nHost: rufin-app.github.io\r\nConnection: close\r\n\r\n" })
        local line = rufin.socket.receive({ id = socket, line = true, timeout = 20 })
        rufin.socket.close(socket)
        return type(line) == "string" and string.sub(line, 1, 5) == "HTTP/"
    end },
}

local tools = {}

-- The `try` button.
function tools.try_helpers()
    local failed = {}
    for _, check in CHECKS do
        local done, right = pcall(check[2])
        if not (done and right) then
            table.insert(failed, check[1])
            if not done then rufin.log.warn(`{check[1]}: {right}`) end
        end
    end
    if #failed == 0 then return say("All {count} answered as they should.", { count = #CHECKS }) end
    return say("{count} did not: {names}", { count = #failed, names = table.concat(failed, ", ") })
end

-- The `download` button: fetches each recording into the export folder, a megabyte at a time,
-- showing how far it is on the `progress` job field.
function tools.download()
    local job = rufin.jobs.start({ title = tr("Downloading the recordings") })
    rufin.files.make_folder({ at = "folder", path = "Example" })
    local fetched = 0
    for place, track in catalog.tracks do
        if rufin.jobs.stopped(job) then break end
        rufin.jobs.update({ id = job, detail = track.title, fraction = (place - 1) / #catalog.tracks })
        local address = catalog.address(track)
        local result = rufin.http.fetch({
            url = address.url,
            headers = address.headers,
            at = "folder",
            path = "Example/" .. track.file,
            chunk = 1024 * 1024,
        })
        if result.size > 0 then fetched += 1 end
    end
    rufin.jobs.finish(job)
    return say("Downloaded {count}", { count = fetched })
end

return tools
