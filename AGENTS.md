# Dig project guardrails

- Read README.md and docs/GAMEPLAY-FLOW.md first. Work in this Git root, never the parent starter repository. Private GitHub only.
- Reuse the existing Studio session for D:\Kode\RobloxGame\dig for ancient anime girls\Dig-for-Ancient-Anime-Girls-Working.rbxlx. Confirm filename, local path, Studio ID and Edit state. Preserve unsaved edits. No phase copies, Play mode or publishing without a request.
- From this root run rojo serve live.project.json --address 127.0.0.1 --port 34874 with Rojo 7.7.1. Verify the live project name in README. Never overlap Script Sync.
- Edit src on disk. Keep Studio maps, lighting and Server.ExpeditionFinds intact. Build default.project.json only to a temporary path for checks. Never overwrite the working place or backups.
- Keep server ownership of encounter state, damage, Tools, plots and income. Use the shared encounter and one victory callback. Keep client code to input and presentation.
- Check the staged diff and build before delivery. Keep generated places, phase archives, credentials and unapproved assets out of Git.
