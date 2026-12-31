# claude-statusline

A status line for Claude Code that shows the model, effort, repo, branch, context used and usage limits.

```
Opus 5.6 (high effort) | my-app | feat/login | ctx 32% (58k tokens)
5-hour limit: 41% used, resets 3:45 PM | weekly limit: 18% used, resets Mon 9:00 AM
```

- **Context:** green below 50%, yellow from 50%, red from 70%.
- **Usage limits:** yellow from 75%, red from 95%. Hidden until Claude Code sends them.
- **Session cost:** an estimate for the whole session, shown only once a usage limit is used up.

## Requirements

macOS or Linux (tested on Ubuntu), Git and [jq](https://jqlang.org). Windows is not supported yet.

## Install

1. If you already have a `~/.claude/statusline.sh`, back it up first. Then copy the script:

   ```bash
   cp statusline.sh ~/.claude/statusline.sh
   chmod +x ~/.claude/statusline.sh
   ```

2. Add this to `~/.claude/settings.json`:

   ```json
   "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" }
   ```

To change when the colors appear, edit the numbers at the top of `statusline.sh`.

## Tests

```bash
bash statusline.test.sh
```

To run them on Linux from a Mac, using Docker:

```bash
docker run --rm -v "$PWD":/app:ro -w /app ubuntu:24.04 bash -c \
  'apt-get update -qq && apt-get install -y -qq git jq >/dev/null && bash statusline.test.sh'
```
