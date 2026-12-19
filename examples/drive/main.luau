-- place = "source": a drive. Rufin reads it with `list`, `describe`, and `file` or `read`; it
-- changes it with `upload`, `make_folder`, `rename` and `remove`; and with `changes` it follows
-- what changed instead of walking it whole every hour. Each may be left out but `list` and
-- `describe`, and one of `file` and `read`. Paths are relative to the drive's root, "" being
-- the root. rufin.d.luau types each answer.
--
-- A cloud drive answers `file(path)` with `{ url, headers }`, where Rufin fetches the bytes, and
-- `upload({ path, size })` with where it sends them. This one has no address for its files: it
-- answers `read` with the bytes themselves, as a drive that encrypts on the device does, and has
-- no `upload`.
--
-- Calls: rufin.files.list, rufin.files.read, rufin.files.write, rufin.files.remove,
-- rufin.files.make_folder

local function place(path)
    if path == "" then return { at = "root" } end
    return { at = "root", path = path }
end

local function entry(item)
    return { name = item.name, folder = item.folder, size = item.size }
end

local drive = {}

-- A folder's entries, or nothing where there is no such folder.
function drive.list(path)
    local done, items = pcall(rufin.files.list, place(path))
    if not done then return nil end
    local entries = {}
    for _, item in items do table.insert(entries, entry(item)) end
    return entries
end

-- One entry, or nothing where there is none.
function drive.describe(path)
    if path == "" then return { name = "", folder = true } end
    local parent, name = string.match(path, "^(.*)/([^/]+)$")
    if parent == nil then parent, name = "", path end
    for _, item in drive.list(parent) or {} do
        if item.name == name then return item end
    end
    return nil
end

-- The bytes Rufin asks for, `length` of them from `offset`. A drive whose service sends ranges
-- asks for only those; this reads the file and cuts.
function drive.read(asked)
    local bytes = rufin.files.read(place(asked.path))
    return string.sub(bytes, asked.offset + 1, asked.offset + asked.length)
end

function drive.make_folder(path)
    rufin.files.make_folder(place(path))
end

-- The file calls have no rename: a copy, then the old one goes. Files only, here.
function drive.rename(names)
    rufin.files.write(place(names.to), rufin.files.read(place(names.from)))
    rufin.files.remove(place(names.from))
end

function drive.remove(path)
    rufin.files.remove(place(path))
end

return drive
