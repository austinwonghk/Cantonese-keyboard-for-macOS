# Cantonese for Mac — v0.3.0 Beta

非官方 Google 廣東話 macOS 輸入法。An independent native macOS input method using Google's Cantonese candidate service (`yue-hant-t-i0-und`), not formal Jyutping. Chrome is not required. This project does not include Google's extension, code, model, trademarks as a logo, or dictionary. Not affiliated with Google or Apple.

## Requirements
macOS 15 or later, native Terminal, Apple Command Line Tools (`xcode-select --install`), internet connection. Apple Silicon is the main target; an Intel build path exists but is untested. v0.3.0 has not yet been compiled or tested on macOS. Future macOS releases are not guaranteed compatible.

## Install or update
Download and unzip the source release. Switch to an English keyboard. From the extracted folder run `bash install.sh`. It builds locally, ad-hoc signs, backs up an existing matching app, registers and enables the input source without sudo. Log out/in, then select 廣東話 (Google) v0.3.0 in the input menu. If registration is not confirmed, run `bash install.sh --register-only` after logging in. No SIP changes are needed. Build-only: `bash build.sh`. Remove: `bash uninstall.sh` (moves installation to backup). To restore an earlier version, switch to English, move the current app aside and copy the backed-up app into `~/Library/Input Methods/`, then log out/in.

## Usage and test checklist
- `nayho` or `neihou` → select 你好 using space or candidate number 1–6. Both spellings returned 你好 first in the original user's Google API test.
- Backspace edits spelling; Escape cancels; Return commits raw spelling; arrow keys or +/- (minus and equals) page through candidates. Space chooses the first candidate on the current page.
- Test quick typing, immediate space, partial candidates, switching apps and keyboards, offline behavior, long spelling, punctuation, light/dark menu icons and memory in Activity Monitor.
- `bash test-google.sh nayho` tests the Google service independently.

## Privacy, service and limitations
The current spelling is sent over HTTPS to Google's Input Tools service as you type. No local persistent history is written. A shared ephemeral in-memory cache has advisory limits of 128 entries and 512 KiB estimated cost; this is not a hard process RAM limit. Google's own data handling applies. Do not type sensitive information with this input method if you do not want the composition sent to Google. The service endpoint is undocumented for third-party use and may change, impose limits, or stop working; no guarantees of availability or permission are made. Review applicable Google terms before public distribution. The wrapper is independent, and the source license does not grant rights to Google's service or software. No prediction, personalization, offline engine or exact Chrome UI parity. New lookups still depend on the network. In particular, rapid repeated selection while waiting, focus changes and IMK candidate interactions need real-world testing.

## GitHub release
Create a repository, upload the contents of this folder (including `.github`), tag `v0.3.0`, and mark the release as a pre-release. Run the included macOS build workflow and complete the checklist on a Mac before advertising it as stable. A local source installer is provided separately for convenience. There is no Developer ID signed/notarized binary or pkg in this release. The MIT license applies to the independent wrapper; change the copyright attribution if desired before publishing. The small icon is a rendered glyph from Noto Sans CJK, not a distributed font file.
