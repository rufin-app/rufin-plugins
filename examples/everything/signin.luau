-- `[sign_in]` in plugin.toml: `function` runs a sign-in step by step, an error being why it
-- failed; `out` signs out; `status` answers who is signed in, in words, or nothing.
--
-- There is no account here: each way below shows how a real sign-in goes. A form asks for what
-- the service needs. The browser way opens the service's page and waits for it to send the
-- person back, as OAuth does: here the page is Rufin's own callback address. A code is typed on
-- another device, as a TV's sign-in is. What a sign-in earns is kept with rufin.secrets.
--
-- Calls: rufin.sign_in.form, rufin.sign_in.callback, rufin.sign_in.browser,
-- rufin.sign_in.returned, rufin.sign_in.code, rufin.sign_in.stopped, rufin.secrets.get,
-- rufin.secrets.set, rufin.random.bytes, rufin.text.url_encode, rufin.time.sleep,
-- rufin.settings.get, rufin.text.translate

local tr = rufin.text.translate

local function with_form()
    local errors = nil
    while true do
        local values = rufin.sign_in.form({
            title = tr("Sign in to Example"),
            text = tr("Any name works; the PIN is four digits."),
            fields = {
                { key = "name", kind = "text", label = tr("Name") },
                { key = "pin", kind = "secret", label = tr("PIN") },
            },
            errors = errors,
        })
        -- Nothing when the person stopped.
        if values == nil then return nil end
        errors = {}
        if values.name == nil or values.name == "" then errors.name = tr("Enter a name.") end
        if not string.match(values.pin or "", "^%d%d%d%d$") then errors.pin = tr("Four digits.") end
        if next(errors) == nil then return values.name end
    end
end

local function with_browser()
    -- Where the browser comes back to. A real service gets it as its redirect address.
    local back = rufin.sign_in.callback()
    rufin.sign_in.browser({
        url = back.redirect .. "?name=" .. rufin.text.url_encode(tr("Browser listener")),
        text = tr("Your browser opens and comes straight back."),
    })
    local returned = rufin.sign_in.returned({ timeout = 300 })
    if returned == nil then return nil end
    if returned == false then error(tr("The browser did not come back.")) end
    return returned.name
end

local function with_code()
    local digits = {}
    for _, byte in { string.byte(rufin.random.bytes(6), 1, 6) } do
        table.insert(digits, tostring(byte % 10))
    end
    rufin.sign_in.code({
        code = table.concat(digits),
        url = "https://github.com/rufin-app/rufin-plugins",
        text = tr("A real service waits for the code here. This one signs in after ten seconds."),
    })
    for _ = 1, 10 do
        if rufin.sign_in.stopped() then return nil end
        rufin.time.sleep(1)
    end
    return tr("Code listener")
end

local WAYS = { form = with_form, browser = with_browser, code = with_code }

local sign_in = {}

function sign_in.sign_in()
    local name = WAYS[rufin.settings.get("sign_in_way")]()
    if name ~= nil then rufin.secrets.set({ key = "name", value = name }) end
end

function sign_in.sign_out()
    rufin.secrets.set({ key = "name" })
end

function sign_in.signed_in_as()
    local name = rufin.secrets.get("name")
    if name == nil then return nil end
    return (string.gsub(tr("Signed in as {name}"), "{name}", name))
end

return sign_in
