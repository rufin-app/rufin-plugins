-- Rufin runs main.luau and calls the functions the table it returns holds, by the names
-- rufin.d.luau gives each place, and the names plugin.toml gives settings, actions, timers and
-- the sign-in. Other files load with `require("name")`, `name` being the path without `.luau`.
--
-- Point luau-lsp at Rufin's rufin.d.luau for completion:
-- https://github.com/rufin-app/rufin/blob/master/rufin.d.luau

local functions = {}

for _, file in {
    "service", "lyrics", "artwork", "metadata", "radio", "search", "events", "scrobbler",
    "output", "actions", "settings", "signin", "tools",
} do
    for name, run in require(file) do
        functions[name] = run
    end
end

return functions
