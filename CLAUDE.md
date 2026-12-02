# Working rules for this repository

This branch holds **Dubai Sheikh Tycoon**, a Roblox game. Read `PROGRESS.md` first.

## Never lose the user's progress (the user's standing instruction)
- Commit and push to the working branch after every finished step, not only at the end of a session.
- Keep `PROGRESS.md` current: what's done, what's left, and how to continue in a new session.
- When a session ends, or a context or usage limit looks close, save everything, push it, tell the user, and send a ZIP backup (`git archive`) with SendUserFile.
- Keep each of the user's projects separate. Don't mix files from other games (for example Metro or Mafia) into this repository.

## Checks before every commit
```bash
selene src
lune run tests/server_test
lune run tests/client_test
rojo build default.project.json -o build/DubaiSheikhTycoon.rbxlx
```
