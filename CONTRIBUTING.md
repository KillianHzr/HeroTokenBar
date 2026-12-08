# Lending a hand

Thank you. Three things make it easy for everyone:

1. **Talk first** for anything bigger than a repair: open an issue, so that nobody works for nothing.
2. **Start from `release`**, and aim your pull request at it. `main` is what players have.
3. **Read [CLAUDE.md](CLAUDE.md)**, whoever or whatever writes your code: where things are, the rules, and the checks to run. The words
   of the game are in [GLOSSARY.md](GLOSSARY.md).

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
CFFIXED_USER_HOME=$(mktemp -d) swift test     # away from your own logs and your own game
./scripts/build-app.sh                        # build/HeroTokenBar.app
open -n --env DELVE_STATE_DIR=/tmp/guild build/HeroTokenBar.app   # with a game of its own
```

A screen that changes comes with pictures, in English and in French. A repair comes with the test that fails without it.

Art has to be original or in the public domain, with its source. By contributing, you put your work under the [MIT license](LICENSE).
