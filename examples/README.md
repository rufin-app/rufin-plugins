# Examples

Two plugins that show every part of the plugin API, working. Copy the parts you need into your
own plugin; a real one adds one or two places.

To try them, add this folder in Rufin: Plugins → Add Source. Both plugins show up, and
reload as you edit them.

## everything

Every place but the drive, with three public-domain recordings from Wikimedia Commons as its
music, served beside Rufin's plugin catalog. Its [`plugin.toml`](everything/plugin.toml) uses every key Rufin reads and every kind of
setting, each explained in a comment.

| File | Shows |
| --- | --- |
| `main.luau` | The table of functions Rufin calls, gathered from the other files |
| `catalog.luau` | The music, shared through `require("catalog")` |
| `service.luau` | `service`: a music service in Add Source, with its own lyrics |
| `lyrics.luau` | `lyrics`: timed lyrics with a translation, and an instrumental |
| `artwork.luau` | `covers` and `artist-images` |
| `metadata.luau` | `similar-artists` and `tag-lookup` |
| `radio.luau` | `stations` on the Radio page and `station-search` in Add Station |
| `search.luau` | `search`: rows in Search and their actions |
| `events.luau` | `now-playing`, `listens`, `favorites`, `library` and `downloads` |
| `scrobbler.luau` | `scrobbler`, and a weekly timer |
| `output.luau` | `output`: a pretend speaker in the output pickers |
| `actions.luau` | Row actions: exporting audio, playlists, favorites, the queue, videos |
| `settings.luau` | Settings that a function answers, buttons, and a daily summary |
| `signin.luau` | A sign-in by a form, the browser or a code |
| `tools.luau` | The helper calls: text, hashes, time, XML, HTML, zlib, AES, JSON, HTTP, sockets |

Its texts go through `rufin.text.translate`. A plugin translated into a language adds
`locales/<language>.json`, which maps the manifest's and the script's English texts to that
language's; without one, the English shows.

## drive

`source`: a drive, the other kind of source, over a folder you pick. A plugin adds a drive or a
music service, not both, so it is a plugin of its own.

They live in Rufin's repository, where a test fails when Rufin gains a place or a call that no
example shows, or an example names a function it lacks. The plugins repository keeps a copy in
its `examples/` folder.
