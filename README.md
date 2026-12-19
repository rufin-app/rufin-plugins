# Rufin plugins

The plugins Rufin lists on its Plugins page. Each plugin lives in its author's own repository;
this repository only points to it. Being listed means the plugin passed the checks and a
maintainer merged it, an issue should go to the repository of the plugin.

## Plugins

<!-- plugins -->
| Plugin | Description | Tags |
| --- | --- | --- |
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

[`examples/`](examples) holds two plugins that show every part of the plugin API, working: start
from them, and add the folder as a source to try them. They are copied each day from Rufin's
[`plugin-examples`](https://github.com/rufin-app/rufin/tree/master/plugin-examples), whose
tests keep them complete.

For autocomplete in your editor, point luau-lsp at
[`rufin.d.luau`](https://github.com/rufin-app/rufin/blob/master/rufin.d.luau).

## plugin.toml

[`examples/everything/plugin.toml`](examples/everything/plugin.toml) uses every key Rufin reads,
each explained in a comment. Only `id`, `name`, `version` and `level` are required; a listing
here also needs `author`, `repository` and `license`.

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
