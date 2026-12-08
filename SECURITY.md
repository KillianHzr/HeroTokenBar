# Security

Tell us in private, through [GitHub's form](https://github.com/KillianHzr/HeroTokenBar/security/advisories/new), not in an issue.
Only the latest version is repaired: the game offers it by itself.

What deserves attention first:

- The official limits, off by default, use the logins of your tools. They stay in memory and only go to the service they belong to.
  Nothing but a press opens the keychain. Code: `Sources/HeroTokenBar/Usage/Limits`.
- An update is only installed if the file is the one GitHub described (SHA-256), if it is this game in that version, and if its
  signature holds. Code: `Sources/HeroTokenBar/App/Update`.
