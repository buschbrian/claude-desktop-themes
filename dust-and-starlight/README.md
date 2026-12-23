# Dust & Starlight

A look for Claude Code in the Claude desktop app: a town of real dark-sky places, each under its own live sky.

![The town, with day over some places and night over others](preview/town.svg)

```
/plugin install dust-and-starlight --marketplace buschbrian/claude-desktop-themes
```

[The main page](../README.md#install) has the steps for the desktop app.

The town runs west to east, so the real line between day and night crosses it. Over each place:

- **Weather**: cloud by layer, rain, snow, fog, lightning and wind, from Open-Meteo, at most every half hour. Chimney smoke leans with the wind.
- **Sky**: the sun and moon at their real height, the moon's phase and tilt, the Milky Way, and the bright stars where they stand now. Sideways, the sun and moon are held inside their plot.
- **Aurora**: shown over the places that might see it when NOAA's Kp is high enough. The thresholds are rough.
- **Town**: windows light at dusk and most go out at local midnight. The camera stands under the best sky in town, and is put away when there is none. Meteors come oftener while a shower's radiant is up.

Click the bare backdrop to walk the town west or east. `/sky-town` opens a board with every place's conditions.

The places are Warrumbungle, Aoraki Mackenzie, Natural Bridges, Gabriela Mistral, Kerry, Pic du Midi, NamibRand and Iriomote-Ishigaki, all certified by DarkSky International. The drawings are impressions, not maps.

## Network

Two requests, shared by every open session: api.open-meteo.com with the eight landmarks' coordinates, and services.swpc.noaa.gov. Nothing about you or your work is sent. Offline, the town still draws from the clock alone, and weather over three hours old is dropped. Open-Meteo's free service is for non-commercial use; its data is CC BY 4.0.

## Change it

- Places: `hooks/places.ts`, with a drawing for each in `hooks/art.ts`. Colors: `hooks/look.ts` for the app, the two tone tables in `hooks/scene.ts` for the sky.
- See it without loading it: `node scripts/preview.mjs <folder> [ISO time] [feed.json] [turn]`
- Check: `claude plugin validate .` and `claude plugin test .`
- After a Claude Code update, copy `make-colors.js` and `make-colors.d.ts` again from the plugin-authoring skill.
- Stars: `scripts/build-stars.mjs`, from the Yale Bright Star Catalogue.
- Turn off: `claude plugin disable dust-and-starlight@claude-desktop-themes`

MIT license. `hooks/make-colors.js` comes unchanged from Claude Code's own kit for making mods.
