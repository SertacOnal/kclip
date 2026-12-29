# README screenshots

These are real UI captures, not generated mockups. The Settings screenshots come from installed Developer ID-signed kclip 0.1.4/build 5 on macOS 27.2.1.

- `history-search.jpg`: the actual MainWindow and Brand rendering code, built into an isolated documentation-only preview. Searching `project` filters six fictional entries to three results, with the selected launch checklist shown in full on the right.
- `settings-general.jpg`: startup, recording and shortcut controls.
- `settings-permissions.jpg`: direct-paste and login-item status.
- `settings-updates.jpg`: installed version and explicit update action.

The history preview uses synthetic HistoryEntry values in memory. It does not instantiate the production AppDelegate, clipboard monitor, vault, Keychain, updater, global shortcut or paste callbacks. The search was exercised through the UI. Its status explicitly says “Demo preview · 6 sample entries · No clipboard access”; recording is shown as paused. The preview was closed after capture. The production app and its saved history were not modified.

The macOS screen-sharing indicator is visible during capture. All screenshots were visually reviewed; no personal clipboard content is included. Review replacements for private data before committing them.
