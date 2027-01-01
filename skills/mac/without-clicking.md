# Without clicking

Look here before driving an app. A command is faster, covers nothing on screen and can be checked.
Learned a new one? Add it here at once, in the right section, without being asked. Only what you saw work.

## Find the command for any setting
1. `defaults export DOMAIN before.plist`, change it once by hand or with `mac`, export again, compare. Also try `-g` and `-currentHost`.
2. Write down the key and value below.
3. Read the value back after writing. Some apps only notice after a restart; say so instead of calling it done.

On Dima's Mac a lasting setting also belongs in `system.defaults` in `~/dotfiles/configuration.nix`, or a new Mac loses it.

## Opens without clicks
- A System Settings page: `open -g "x-apple.systempreferences:ID"`; `-g` keeps it in the background.
  IDs: `com.apple.` + `Desktop-Settings`, `ControlCenter-Settings` (menu bar), `Appearance-Settings`, `Displays-Settings`, `Lock-Screen-Settings`, `Trackpad-Settings`, `Accessibility-Settings`, each ending `.extension`.

## Written by command and seen working
| Setting | Command |
| --- | --- |
| New Finder windows open in a folder | `defaults write com.apple.finder NewWindowTarget PfLo` and `defaults write com.apple.finder NewWindowTargetPath "file:///Users/NAME/Downloads/"`, no restart |
| Dock opens and closes instantly | `defaults write com.apple.dock autohide-delay -float 0` and `defaults write com.apple.dock autohide-time-modifier -float 0`, then restart the Dock |
| Finder toolbar | quit Finder, write `NSToolbar Configuration Browser` in com.apple.finder, open Finder. Full example in `~/dotfiles/configuration.nix`. AirDrop is `com.apple.finder.AirD`; an app is `com.apple.finder.loc ` (ends in a space) plus its path under `TB Item Plists`, keyed by its place in the list from 0 |
| Finder smart folder | write a `.savedSearch` plist to `~/Library/Saved Searches/`, `open -g` it. Example in `~/dotfiles/home/Library/Saved Searches/`. Test the query with `mdfind` first |
| Open a sidebar section in a Finder window | System Events: set attribute `AXDisclosing` of its row to true |
| Wallpaper | `osascript -l JavaScript ~/dotfiles/home/bin/daily-wallpaper.js FOLDER` sets today's picture from a folder, no permission needed, current Space only. System Events' rotation settings fail on macOS 27 |

## Keys System Settings and Finder write
Seen by changing the switch and reading the key. Writing them by command is not tried yet; move a row up once it is.

| Setting | Domain | Key = value |
| --- | --- | --- |
| Minimize into app icon | com.apple.dock | minimize-to-application = true |
| Minimize animation | com.apple.dock | mineffect = scale |
| Bounce when apps open | com.apple.dock | launchanim = false |
| Group windows by app | com.apple.dock | expose-group-apps = true |
| Drag to top opens Mission Control | com.apple.dock | enterMissionControlByTopWindowDrag = false |
| Title bar double-click | -g | AppleActionOnDoubleClick = Fill |
| Scroll bar jumps to click | -g | AppleScrollerPagingBehavior = true |
| Pointer speed | -g | com.apple.trackpad.scaling = 1.0 (notch 5 of the slider) |
| Three-finger drag | com.apple.AppleMultitouchTrackpad | TrackpadThreeFingerDrag = true, TrackpadThreeFingerHorizSwipeGesture = 0, TrackpadThreeFingerVertSwipeGesture = 0 |
| Clock date and weekday hidden | com.apple.menuextra.clock | ShowDate = 2, ShowDayOfWeek = false |
| Battery percentage | -currentHost com.apple.controlcenter | BatteryShowPercentage = true |
| Menu bar icon | -currentHost com.apple.controlcenter | Bluetooth = 2 (shown), Spotlight = 8 (hidden) |
| Search the current folder | com.apple.finder | FXDefaultSearchScope = SCcf |
| Extension change warning | com.apple.finder | FXEnableExtensionChangeWarning = false |
| Folders on top | com.apple.finder | _FXSortFoldersFirst = true |
| Display off timer, read only | `pmset -g custom` | displaysleep, minutes |

## Needs a click, no command found
- Finder sidebar entries: select the item, `File > Add to Sidebar`, Finder in front. `LSSharedFileList` crashes on macOS 27.
- Privacy permissions: page opens with `x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles` (or `Privacy_Automation`, `Privacy_FilesAndFolders`, `Privacy_AudioCapture`). Automation has no add button; macOS asks when the app first uses it. Only on the user's word.
- In a System Settings app picker, cmd+shift+g and a typed path works through System Events `keystroke`.

## Traps
- Bringing an app forward while the user types sends their keys into it. Wait for a pause, then give focus back.
- A saved value is not always the live one: `Clicking = 1` was saved while tap to click was off. Check the page too.
- An open dropdown draws over every window, even from a covered app, so `mac` refuses one there. Use a command.
- Finder's "Other…" folder picker ignores clicks and the go-to-folder key. Use the command above.
