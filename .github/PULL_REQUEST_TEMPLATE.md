## Summary / 摘要


## Checks / 验证

- [ ] `swift run CodexQuotaCoreCheck`
- [ ] `swift build --product CodexQuotaApp`
- [ ] `swift build --product CodexQuotaLauncher`
- [ ] Visual or lifecycle behavior unchanged, or `DESIGN.md` / docs updated first

## Boundaries / 边界

- [ ] Does not read `auth.json`, session contents, cookies, Keychain data, or private web APIs
- [ ] Does not commit OpenAI, Apple, or third-party artwork without redistribution rights
- [ ] Keeps the public edition menu-bar only unless the issue explicitly expands scope
