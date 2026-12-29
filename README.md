# Rufin plugins

The plugins Rufin lists on its Plugins page. Each plugin lives in its author's own repository;
this repository only points to it. Being listed means the plugin passed the checks and a
maintainer merged it, an issue should go to the repository of the plugin.

## Plugins

<!-- plugins -->
| Plugin | Description | Tags |
| --- | --- | --- |
| [Auto Album Rating](https://github.com/kuscoo/rufin-plugin-auto-album-rating) | Rates each album with the average of its track ratings | Metadata |
| [Kugou](https://github.com/screwys/rufin-plugin-kugou) | Lyrics timed word by word, with Chinese translations | Lyrics, 中文 |
| [NetEase](https://github.com/screwys/rufin-plugin-netease) | Synced lyrics, some word by word |  |
<!-- /plugins -->

This table updates itself from the plugins' manifests.

## Add your plugin

1. Put it in a public git repository, with `plugin.toml`, `main.luau` and a
   license file. Try it in the app first: Plugins → Add Source → its folder. It also reloads automatically when edited.
2. Commit and push. Then, on its page in Rufin, press **Submit**: it opens this repository with
   your entry written.

   You can also open [a new entry](https://github.com/rufin-app/rufin-plugins/new/main?filename=plugins%2F&value=repository%20%3D%20%22https%3A%2F%2Fgithub.com%2Fyou%2Frufin-plugin-%3Cid%3E%22%0Acommit%20%3D%20%22%3Cthe%20full%20id%20of%20the%20commit%20to%20list%3E%22%0A) yourself, add your plugin's id to the file name and fill
   in both lines.
3. A check comments with what the plugin can reach and an address to try it from. A maintainer
   merges it.

To update, bump `version` in `plugin.toml`, commit, push and press **Submit** again: it opens your
entry with the new commit to put in it. No release or tag needed.

For autocomplete in your editor, point luau-lsp at
[`rufin.d.luau`](https://github.com/rufin-app/rufin/blob/master/rufin.d.luau).

## plugin.toml

Every key Rufin reads, in one example. Only `id`, `name`, `version` and `level` are required;
a listing here also needs `author`, `repository` and `license`.

```toml
id = "example"             # letters, digits and dashes; the plugin's one name
name = "Example"
version = "1.2.0"
level = 1                  # the plugin API it needs; a Rufin that knows less won't install it
                           # (Rufin's crates/plugins/levels.toml lists what each level added)
summary = "One line for its row"
description = """
What it is and how to use it, in plain paragraphs. Shows on its page."""
author = "you"
repository = "https://codeberg.org/you/rufin-plugin-example"
homepage = "https://example.org"
license = "GPL-3.0-or-later"
tags = ["lyrics", "es"]    # see Tags below

# What it adds to Rufin. Each place calls a function your main.luau returns.
[[adds]]
place = "lyrics"

# What it may reach. Rufin shows this before installing and asks again when an update
# wants more.
[access]
internet = ["example.org"] # covers api.example.org too
any_site = false
library = false            # read tracks, albums, artists and favorites
history = false            # read what was listened to
playlists = false          # read, make and fill playlists
favorites = false          # set favorites and ratings
playback = false           # see and control what plays

# Its settings, drawn on its page. `when` shows one only while another has a value.
[[setting]]
key = "quality"
kind = "choice"
label = "Quality"
choices = [{ value = "high", label = "High" }, { value = "low", label = "Low" }]
default = "high"

[[setting]]
key = "token"
kind = "secret"
label = "Token"
when = { key = "quality", is = "high" }

# A link to a page of its site, in Go to and among a page's links.
[[link]]
site = "Example"
on = ["artist", "album"]
url = "https://example.org/{artist}/{album}"

# An entry in a row's menu. The function gets the row.
[[action]]
title = "Send to Example"
on = ["track", "album"]
function = "send"

# A function Rufin runs on its clock: every N seconds (60 or more), daily = "03:30",
# or weekly = "mon 03:30".
[[timer]]
function = "tidy"
daily = "03:30"

# A sign-in to its service, run step by step by `function`.
[sign_in]
function = "sign_in"
out = "sign_out"           # optional
status = "signed_in_as"    # optional: who is signed in, in words
```

Places, and the function each one calls:

- `lyrics`: `lyrics_search`, and `lyrics_fetch` for a result without its lyrics.
- `scrobbler`: `scrobble`, and `scrobble_now_playing`.
- `now-playing`, `listens`, `favorites`, `library`, `downloads`: told what happened, through
  `now_playing`, `listened`, `favorite_changed`, `library_changed` and `download_changed`.
- `search`: `search`, results in Search.
- `station-search`: `station_search`, for Add Station. `stations`: a section on the Radio page.
- `covers`: `cover`. `artist-images`: `artist_image`. `similar-artists`: `similar_artists`.
  `tag-lookup`: `tag_search` and `tag_lookup`.
- `source`: a drive, through `list`, `describe`, `file` or `read`, and the calls that change it.
- `service`: a music service, through `library`, `find`, `album`, `artist`, `stream`, and
  `favorite` and `lyrics` where it has them. A plugin adds a drive or a music service, not both.
- `output`: renderers in the output pickers, through `outputs`, `load`, `play`, `pause`,
  `stop`, `seek`, `volume` and `status`.

[`rufin.d.luau`](https://github.com/rufin-app/rufin/blob/master/rufin.d.luau) types each of these
and every call a script can make.

Setting kinds, and the keys each takes besides `key`, `label`, `description`, `group` and `when`:

- `toggle` (`default`), `text` (`default`, `placeholder`, `lines`), `secret`,
  `server-address`, `folder`, `file`, `playlist`, `job`
- `choice` (`choices`, `default`, `segments`, or `from` to have a function list them),
  `several` (`choices`, `default` as a list)
- `number` (`min`, `max`, `step`, `default`, `slider`), `duration` (`min`, `max`, `default` in
  seconds), `time` (`default` as `"18:30"`)
- `list` (`choices`, `switches`), `pairs` (`name_label`, `value_label`)
- `label` (`value`, or `from`), `button` (`action`), `link` (`url`)

Tags: `lyrics`, `scrobbling`, `radio`, `streaming`, `cloud`, `metadata`, `artwork`, `export`,
`devices`, `video`, `podcasts`, `social`, or a language code such as `es` for a plugin made for
its listeners.

Other files: more `.luau` files load with `require("name")`, and `locales/<language>.json`
translates the manifest's and the script's texts, keyed by their English.

## What belongs here

A plugin may be an integration with an unstable service, or simply something that doesn't need to be maintained as a part of the app. 

These go to [Rufin](https://github.com/rufin-app/rufin) as an issue instead:

- bugs in Rufin, including a plugin call that misbehaves (should opened by a plugin maintainer);
- features everyone would want, whatever services they use;
- something a plugin needs that the plugin API can't do yet. Describe the general need and what you want to enable. 

An issue there is about what Rufin's API does, never about a service: don't name the service
a plugin works with or what you want from it. Not "this service's lyrics show wrong timings",
but "the lyrics parser drops a timing syntax the format allows".

The API won't grow to run programs, open files the person didn't pick, draw its own interface, or have anything to do with DRM.

## Rules

- A free license, so anyone can carry the plugin on if its author stops.
- Auditable code: nothing obfuscated or minified.
- It does what it says, only requests what it needs, and doesn't track anyone.
- No works its author has no rights to.
- It doesn't pretend to be a part of Rufin.

Maintainers can remove plugins that break these rules or stay broken.

## Good to know

- An id like `netease` belongs to one plugin. Plugin issues go to the plugin's own repository.
- If a plugin is left unmaintained, anyone can fork the plugin and open a pull request pointing its entry at
  the fork. Existing installations would get the update.
- Removing an entry stops only new installs; while plugin itself keeps working.
