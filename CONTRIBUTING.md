# Contributing to Cleana

Thanks for helping. Cleana deletes files, so safety comes before new features.

## Reporting a bug

Open an issue with:

- your macOS version and Cleana version (Settings > About)
- what you did, what you expected, and what happened
- the path involved, if a file was offered or removed that shouldn't have been

If Cleana removed something it shouldn't have, put "Data loss" in the title so it gets looked at first.

## Suggesting something to clean

Open an issue with the folder path, which tool creates it, and a source saying it is safe to
delete (the tool's own docs are best). Paths that hold user data, sessions or settings won't be
added.

## Pull requests

- Keep each pull request to one change, and explain why in the description.
- Follow the code style around you: 4-space indent, SwiftUI, Swift concurrency.
- Add or update tests in `CleanaTests` for anything that changes what gets scanned or removed.
- New clean targets go in `Cleana/Library/Services/Catalog*.swift`.

## Building

The project needs Xcode 27.2 or later (it uses the JSON project format). The official build links two private packages (shared app
helpers and usage counting) that aren't in this repo, so the project won't build as is. Read
the code, open issues, and send pull requests; they are built and tested before merging.
