@CONTRIBUTING.md

# Easy to break

- `install.sh`: keep everything inside `main()`, called on the last line, so a cut-off `curl | bash` download does nothing.
- `install.sh`: do every check before changing any file, and back up before overwriting.
- `statusline.sh`: keep the "install.sh looks for this line" comment. The installer uses it to recognise our script.
- Installer tests must use a temporary home folder, never the real `~/.claude`.
