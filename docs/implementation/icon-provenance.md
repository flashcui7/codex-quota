# Local official icon provenance

The build uses two separate PNG resources from the user's installed desktop app:

| Use | Source filename under `Contents/Resources/` | Private build destination |
| --- | --- | --- |
| Application and diagnostic-window icon | `icon-codex-light.png` | `Contents/Resources/CodexIcon.png` |
| Menu Codex row, rendered as a system template | `chatgptTemplate@2x.png` | `Contents/Resources/GPTTemplate.png` |

`scripts/build-dev-app.sh` checks `/Applications/ChatGPT.app`, then `/Applications/Codex.app`, and compares each source file's SHA-256 with its copied destination. The menu template must decode as an image with positive dimensions. Missing required resources stop the build before replacing the installed app.

## Reference sample

Rechecked on 2026-09-09 in `/Applications/ChatGPT.app/Contents/Resources/`:

- Codex icon: 1024 × 1024; SHA-256 `de7d43f3386105ab20952958c2c25beb0d903e2aeb6e1aef57c49a648c0d1c07`.
- GPT template: 36 × 36; SHA-256 `765aa1492d54ec0cf802fe376c58c64c49ed13eaeb01a838672c38f086fac45f`.

These hashes identify that sample, not a permanent allowlist. Future installations compare the current local originals with their copies; never replace an updated official resource just to match this record. Both files are copied byte-for-byte and stay out of the public source tree. Do not redraw, recolor, filter, or trace the originals; template tint is applied only when rendering the menu row.
