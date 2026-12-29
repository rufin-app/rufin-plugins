# Auto Album Rating

A [Rufin](https://github.com/rufin-app/rufin) plugin that rates each album with the
average of its track ratings, so that albums can be sorted by rating.

Requires Rufin 0.23.0 or later.

## Features

- Updates an album when you rate one of its tracks in Rufin.
- Rates the whole library with one button.
- Rounds to the nearest half star and ignores unrated tracks.
- Keeps album ratings you set yourself, unless you choose to replace them.
- Carries on after an error and records it in a log.
- Available in English, French, German, Spanish, Estonian, Portuguese, Russian,
  Swedish, Turkish, Simplified Chinese and Traditional Chinese.

## Install

1. Download or clone this repository.
2. In Rufin, open **Preferences → Plugins → Add Source** and choose the folder.
3. Allow plugins and the requested permissions.
4. On the plugin's page, press **Rate all albums**.
5. In the Albums view, sort by **Rating**.

## Error log

Choose a folder in the plugin's settings to get `auto-album-rating-errors.txt`
(last 500 lines). Each **Rate all albums** run adds a summary line. **Copy error log** puts the same text on the clipboard. The log
holds artist names and album titles: check it before sharing it.

## Good to know

- With a music server such as Navidrome, album ratings are also sent to the server.
  Removing the plugin does not remove them.
- Ratings made outside Rufin may not update the album: press **Rate all albums**.
- Errors that happen in Rufin after the plugin hands over a rating (for example
  while sending it to the server) appear in Rufin's own log, not in this one.

## Contributing

Luau reads decimal numbers with the system locale: avoid literals such as `0.5`,
which stop the script from loading where the decimal separator is a comma.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
