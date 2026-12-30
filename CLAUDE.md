# Game Farm

A Godot 4.8 game. `README.md` covers the controls and what each file does.

More than one computer works on this project, through a shared Git repository. Chats and memory don't carry over between computers, so write anything the others need to know in this file or `README.md`.

## Every change

1. Start: run `git status`. If the tree is clean, run `git pull --ff-only`. If there are uncommitted changes, or the branches have diverged, tell the user before going on. Never discard work you didn't do.
2. After pulling, refresh Godot's cache so that new scripts and sounds are found: `godot/Godot_v4.8-stable_win64_console.exe --headless --path game --import`. A new clone has no `godot` folder: run `Play.bat` once to download it.
3. If another computer may be working at the same time, use a branch and merge it into `main` when done.
4. Finish: run `game/tests/run.sh` with the full path of `godot/Godot_v4.8-stable_win64_console.exe`, then commit and push. If the push is rejected, pull, resolve any conflicts, test again and push. Never force-push.

Commit the `.uid` and `.import` files that Godot makes beside scripts and sounds.

Commit as the user, `Eric Policky <21198945+epolicky@users.noreply.github.com>`, not as Claude: set `user.name` and `user.email` to that if they aren't already, and never override the author or committer. Keep the `Co-Authored-By: Claude …` line at the end of the message. Sign commits where the computer has a signing key set up.

## Updating the download on policky-hq

The download page is https://claude.ai/artifact/XHRLNtFHs8Q3QJr2DXgGJ9. Update it only when the user asks, and only from an up-to-date `main` with everything committed and pushed. Otherwise it can lose another computer's changes.

Run `python policky-hq/build.py`, then publish the files in `policky-hq/site` to that same artifact. Folders extracted from the page's zip are for playing, not editing.
