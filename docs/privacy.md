# Copiary Clipboard Privacy Policy

Effective date: September 15, 2026. Updated December 26, 2026, for version 1.1.

Copiary Clipboard is a local clipboard history utility maintained by jo9900.

## Data on your Mac

After you enable history, Copiary Clipboard reads new text and links from the system
clipboard while running. It stores at most 20 recent and 20 pinned entries, each with a random
identifier, copy time, and pin state, in its sandbox's Application Support/ClipNest/history.json file. It stores
your recording and pause choices, global shortcut, and the identifiers of apps you choose
to ignore in the app's preferences. It checks which app is in front to apply that list, but
does not store where a clip came from. Launch at login is managed
by macOS. History is local JSON and is not separately encrypted by the app.

Copiary Clipboard makes no network requests and has no network entitlement. It has no account,
advertising, analytics, tracking, telemetry, or cloud synchronization. Clipboard
contents and settings are not transmitted to the developer or third parties.

## Your controls

Pause recording from settings or the menu bar. Delete an individual clip from its
context menu, or choose Clear All to delete the local history file. If you have pinned clips,
Clear All lets you keep them or clear everything. Pinned clips stay until you unpin or
delete them. Clear All does
not clear the current system clipboard or copies that may exist in your Mac backups.
Quit Copiary Clipboard to stop reading the clipboard. Disable Launch at login to stop automatic
startup. You can also revoke clipboard access in macOS settings where available.

Copiary Clipboard skips contents with concealed, transient, auto-generated, or supported
password-manager markers. It cannot detect all sensitive content; ordinary unmarked
passwords or other private text may be stored. The ignored apps list uses the app in front
and cannot recognize background helpers or browser extensions. Pause recording before copying them.

## Contact

For questions, [open a GitHub issue](https://github.com/jo9900/CopiaryClipboard/issues).
Do not include your clipboard history or other private information in public issues.
