# Flutter package assets

| Resource                     | Source in this repository                    | Flutter package destination   |
| ---------------------------- | -------------------------------------------- | ----------------------------- |
| Cocoly mark                  | `web/app/public/logo.png`                    | `cocoly_chat/assets/logo.png` |
| Figtree, weights 400–900     | `web/app/public/fonts/Figtree-*.ttf`         | `cocoly_chat/assets/fonts/`   |
| Chat and close icons         | Vector paths from `web/app/public/widget.js` | `cocoly_chat/assets/icons/`   |
| Chat send and receive sounds | `web/app/public/sounds/chat/`                | `cocoly_chat/assets/sounds/`  |
| Audio call hold cue          | `web/app/public/sounds/call/hold.wav`        | `cocoly_chat/assets/sounds/`  |

Figtree's bundled `OFL.txt` comes from the [Figtree project](https://github.com/google/fonts/blob/main/ofl/figtree/OFL.txt). The web chat remains the visual reference; its code is not embedded in the Flutter package.
