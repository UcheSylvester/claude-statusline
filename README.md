# claude-statusline

A status line for Claude Code that shows the model, effort, repo, branch, context used and usage limits.

```
Opus 5.6 (high effort) | my-app | feat/login | ctx 32% (58k tokens)
5-hour limit: 41% used, resets 3:45 PM | weekly limit: 18% used, resets Mon 9:00 AM
```

- **Context:** green, then yellow from 50% and red from 70%.
- **Usage limits:** yellow from 75% and red from 95%. Hidden until Claude Code sends them.
- **Session cost:** an estimate for the whole session, shown only once a usage limit is used up.

## Requirements

macOS or Linux (tested on Ubuntu), Git and [jq](https://jqlang.org). Windows is not supported yet.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/UcheSylvester/claude-statusline/main/install.sh | bash
```

If you'd rather read the code first, clone the repo and run the installer from there:

```bash
git clone https://github.com/UcheSylvester/claude-statusline.git
cd claude-statusline
./install.sh
```

The installer copies `statusline.sh` to `~/.claude` and turns it on in `~/.claude/settings.json`, after making a backup of your settings. If you already have a different status line, it stops and changes nothing.

### Update

Run the same `curl` command again. From a clone, run `git pull` and then `./install.sh`.

If you edited `~/.claude/statusline.sh`, your version is saved next to it as a backup first.

### Uninstall

1. Remove the `statusLine` block from `~/.claude/settings.json`.
2. Delete `~/.claude/statusline.sh`.

## Change the warning levels

The defaults work without any setup. To change one, add it to the `env` block of `~/.claude/settings.json`. You only need the ones you want to change:

```json
"env": {
  "STATUSLINE_CONTEXT_WARN": "40",
  "STATUSLINE_LIMIT_CRITICAL": "90"
}
```

| Setting | What it changes | Default |
| --- | --- | --- |
| `STATUSLINE_CONTEXT_WARN` | Context turns yellow | 50 |
| `STATUSLINE_CONTEXT_CRITICAL` | Context turns red | 70 |
| `STATUSLINE_LIMIT_WARN` | Usage limits turn yellow | 75 |
| `STATUSLINE_LIMIT_CRITICAL` | Usage limits turn red | 95 |

- Use whole numbers from 0 to 100. Anything else uses the default.
- Keep yellow lower than red, or yellow never shows.
- If you remove a setting, restart Claude Code to go back to the default.

## Tests

```bash
bash statusline.test.sh
bash install.test.sh
```

To run them on Linux from a Mac, using Docker:

```bash
docker run --rm -v "$PWD":/app:ro -w /app ubuntu:24.04 bash -c \
  'apt-get update -qq && apt-get install -y -qq git jq curl >/dev/null && bash statusline.test.sh && bash install.test.sh'
```

## License

[MIT](LICENSE)
