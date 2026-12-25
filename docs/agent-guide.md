# Using Onkei as an agent

Onkei plays looping background sounds on the owner's phone or browser. The MCP
tools steer the player that is open there. Nothing plays on the computer that
runs the server.

## Which tool to use

| The owner wants | Use |
| --- | --- |
| "Play rain and a campfire" | `play_mix` |
| "Add some wind" | `play_mix` with `add: true` |
| "Play my sleep mix" | `play_preset`, with the name from `get_player` |
| "The thunder is too loud" | `get_player` for the current volume, then `set_volume` |
| "Turn it all down" | `set_volume` without `sound` |
| "No birds" | `remove_sounds` |
| "Stop" or "carry on" | `set_playing` |
| "Fade out in half an hour" | `set_sleep_timer` with `minutes: 30` |
| "Remember this one" | `save_preset` |

Take sound ids from `list_sounds`. Do not guess them. The owner's own files have
ids that start with `custom-` and are listed under `own_sounds` in `get_player`.

## Mixing

- Pick one bed that fills the space (rain, brown, pink, waterfall, ocean) at 0.4 to 0.7.
- Add one or two details (campfire, birds, crickets, thunder) at 0.2 to 0.5.
- Two or three layers usually sound better than five. The limit is 8.
- For sleep, choose brown, rain, ocean or crickets. Avoid birds and loud thunder.
- For focus or to mask voices, choose white, pink, fan or waterfall.
- Volumes follow hearing: 0.5 sounds about half as loud as 1.

Example, a rainy night by the fire:

```json
{ "layers": [
  { "sound": "rain", "volume": 0.55 },
  { "sound": "campfire", "volume": 0.4 },
  { "sound": "thunder", "volume": 0.25 }
] }
```

## Sleep timer

`minutes` is when the sound is fully silent, and `fade_minutes` is the part of
that spent fading. `minutes: 30, fade_minutes: 10` plays at full level for 20
minutes and then fades for 10. The player has to be playing first. A new timer
replaces the old one, `minutes: 0` cancels it, and pausing cancels it too.

## When something goes wrong

- **No player is connected**: Onkei is closed, or the phone cannot reach the
  server. Ask the owner to open the app. Do not retry in a loop.
- **`needs_tap` is true**: iOS only lets sound start from a tap. The mix is
  ready, so ask the owner to tap play. Later changes work without a tap.
- **The player did not answer**: iOS froze the app in the background, which
  happens when it is paused. Ask the owner to open it.
- **Several players**: commands go to the one that is playing, or else the one
  used last. Pass `player` to choose.

## Be considerate

- Look at `get_player` before you replace a mix that is playing.
- Someone may be asleep. Do not raise volumes or start sounds unless asked.
- Presets live only on the owner's device. `save_preset` overwrites a preset
  with the same name and `delete_preset` cannot be undone, so do either only on request.
