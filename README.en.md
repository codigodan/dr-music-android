# DR Music Free for Android

[Español](README.md) · **English**

A **free and open-source** music player for Android. It is the mobile version of DR Music Free
for desktop, built with Flutter. It searches and plays music from YouTube right on your phone
with [yt-dlp](https://github.com/yt-dlp/yt-dlp), with no server and no ads.

> **Status:** in development (phase 5 of 5). Phases 1 to 4 are done.

The app is available in **Spanish, English and Portuguese**. It follows your phone's language
(Spanish if your language isn't available) and you can change it in Settings → Language.

## Features

| Phase | Features | Status |
|---|---|---|
| F1 | Search and play from YouTube with yt-dlp, background playback, notification and lock screen controls, "Update YouTube (yt-dlp)" button and a battery guide for Xiaomi/HyperOS | Done |
| F2 | Likes, playlists, downloads (M4A/AAC, or Opus when there is no M4A), library, history and automatic mixes | Done |
| F3 | Music stored on your phone and live radio ([Radio Browser](https://www.radio-browser.info)): countries by continent, "Surprise me" and genres from all over the world | Done |
| F4 | Synced lyrics ([LRCLIB](https://lrclib.net)) saved for offline use, sync adjustment, manual "Find lyrics" (fixing title and artist) and a full-screen karaoke mode | Done |
| Extras | Tabbed search (songs, artists, playlists and albums) with infinite scroll; autoplay, "Start radio" and "For you" without repeating what you just heard; sleep timer; backup to a file; new version notice | Done |
| F5 | Final design, interactive radio globe (tap a place and hear its stations), welcome screen with your name, app-wide background, artwork for your phone's music, searching your own music and filtering the library by genre and order, automatic genres and genre mixes, languages (Spanish, English and Portuguese), signed APK, website and release | In progress |

## For 1.1

Version 1.0 is feature-complete. New ideas are listed here and will come after the first release:

- (Empty for now.)

## Installation

The APK is published in the **Releases** section of this repository (it is not on the Play Store).
Download `DR-Music-Free-vX.Y.Z.apk`, open it on your phone and allow installs from that source
when Android asks.

## Building from source

Requirements: stable Flutter (3.50 or newer), Android SDK and JDK 17 or newer.

```bash
flutter pub get
flutter run            # on a phone connected over USB
flutter build apk      # test APK
```

Translations live in `lib/l10n/app_es.arb` (main), `app_en.arb` and `app_pt.arb`.

## Technologies

- [Flutter](https://flutter.dev): user interface.
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) inside the app through
  [youtubedl-android](https://github.com/yausername/youtubedl-android) (includes Python and QuickJS).
  It can be updated from Settings with "Update YouTube (yt-dlp)".
- [just_audio](https://pub.dev/packages/just_audio) and [audio_service](https://pub.dev/packages/audio_service):
  background playback.
- [Riverpod](https://riverpod.dev): app state.
- [LRCLIB](https://lrclib.net): lyrics. [Radio Browser](https://www.radio-browser.info): radio stations.
  [Deezer](https://developers.deezer.com/api) and [iTunes Search](https://performance-partners.apple.com/search-api):
  artwork for music without a cover and each song's genre (no API keys).

## Legal notice

**DR Music Free is a personal, educational, non-profit project.** It has no ads,
charges nothing and collects no user data.

- Respect the **copyright** of artists and labels. Don't download or share
  protected content without permission.
- Respect the **[YouTube Terms of Service](https://www.youtube.com/t/terms)**.
  Each user is responsible for how they use the app.
- Lyrics come from LRCLIB and belong to their authors; they are shown for personal use only.
- This project is not affiliated with, sponsored by or endorsed by YouTube or Google.
- It only works with YouTube, the music stored on your phone and public radio stations
  (Radio Browser). It doesn't download from other streaming services.

## License

© 2026 Código Dan. Distributed under the
[GNU General Public License v3.0](LICENSE) (GPL-3.0), because it uses youtubedl-android, which is GPL-3.0.
You may use, study, modify and share this program, as long as the versions you
distribute remain GPL-3.0 and include their source code.
