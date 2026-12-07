# All My YouTube

A static, browser-only dashboard for your YouTube data: watch history, liked videos, playlists, subscriptions, search, “On this day,” rediscovery, stats, and a built-in player. There is no app server, account system, or tracking. Imported data is read and stored in the visitor’s browser on their own device.

## Files

| File | Purpose |
| --- | --- |
| `index.html` | The complete single-file app |
| `manifest.webmanifest`, `icon-192.png`, `icon-512.png`, `sw.js` | Installable app metadata, icons, and offline support |
| `YouTube.bat` | Optional portable Windows player/downloader integration (mpv) |

## Publish with GitHub Pages

This repository is `flrtemis/YouTube`. Once GitHub Pages is enabled for the branch containing these files, the project site will be available at:

**https://flrtemis.github.io/YouTube/**

In GitHub, open **Settings → Pages** and choose **Deploy from a branch**, then select the branch containing this site and `/(root)`. If publishing from a working branch, change the Pages source to `main` after this work is merged there. Pages can take a minute or two to publish after the first save.

The app and built-in player need to be opened through the HTTPS Pages URL; opening `index.html` as a local file will not enable all browser features.

## Optional: enable “Sign in with Google”

The app can use Google sign-in for likes, playlists, and subscriptions. Google handles sign-in itself; the app requests the read-only `youtube.readonly` permission and never sees a password. The Google Client ID is optional: each visitor can configure it in the app, or you can configure a shared one.

1. Create a project in [Google Cloud](https://console.cloud.google.com/projectcreate) and enable the [YouTube Data API v3](https://console.cloud.google.com/apis/library/youtube.googleapis.com).
2. In [Google Auth Platform](https://console.cloud.google.com/auth/overview), set the audience to **External**, add test users as needed, and add the scope `https://www.googleapis.com/auth/youtube.readonly` under **Data access**.
3. Create a **Web application** OAuth client and add `https://flrtemis.github.io` as an authorized JavaScript origin.
4. Either enter the Client ID in the app’s settings (gear icon → **Sign in with Google setup**) or add it to the `GOOGLE_CLIENT_ID` constant in `index.html` before publishing.

While the app is in Google’s Testing mode, only listed test users can sign in. Google may show an unverified-app warning for a personal project.

**Watch history caveat:** Google’s YouTube API does not expose watch history for US accounts. Import a Google Takeout export for watch history; the app can also import a plain text list of YouTube links. Data is stored locally in the browser.

## Optional: Windows player (`YouTube.bat`)

The included portable Windows script can set up mpv, yt-dlp, and ffmpeg in its own folder (without installing them system-wide), and register a `ytplay:` link so supported “Play in mpv” actions can open the desktop player. The app also offers the script for download. Run the script only on Windows and review it first if you want to inspect what it does; first-run setup downloads third-party software. YouTube’s Terms of Service generally restrict downloading videos except where YouTube provides that option, so only save content you have the right to keep.

## Try it

Open the Pages URL and import a Google Takeout `.zip` or a plain `.txt` list of YouTube links. The app reports what it imported and what it skipped.

## Credits

Inspired by [PierreBeur/youtube-history-viewer](https://github.com/PierreBeur/youtube-history-viewer) (thumbnail browsing and browser-local imports). Its ideas were rebuilt from scratch rather than copying code.
