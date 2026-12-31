# Contributing

Found a bug or have an idea? Open an issue first, so we can agree on it before you write code.

## Making a change

1. Fork the repo and create a branch.
2. Write a failing test, then make it pass.
3. Run both test files (commands below).
4. Open a small PR that links the issue.

Tests must pass on macOS and Linux before a PR can be merged. The maintainer merges PRs.

## Code rules

- Must work with Bash 3.2, the version that comes with macOS.
- Must work with both macOS and Linux commands (`date`, for example, differs).
- No new dependencies beyond Git and jq without agreeing on it in an issue.
- If you change a setting or what people see, update the README.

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
