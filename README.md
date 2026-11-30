<p align="center"><img src="Assets/AppIcon.png" width="128" alt="Instagram References app icon"></p>

<h1 align="center">Instagram References</h1>

<p align="center">Save Instagram posts and carousels to a folder on your Mac.</p>

Paste a link, pick a folder, and save the photos and videos in carousel order. Each saved post includes a Finder shortcut back to Instagram. The app is built with SwiftUI and uses [gallery-dl](https://gdl-org.github.io/docs/) to fetch the media.

## Build and run

You’ll need **macOS 14 or later**, **Xcode with Swift 6**, and **Homebrew**.

```sh
brew install gallery-dl
git clone https://github.com/nemesis312/bc-ig-downloader.git
cd bc-ig-downloader
bash build.sh
open "Instagram References.app"
```

The build creates and signs a local app bundle. It also includes the custom Finder and Dock icon. Quit the app before reopening a rebuilt copy.

## Save a reference

1. Paste a direct Instagram post or reel link.
2. Choose a destination folder and click **Save Post**. The app remembers your last destination.
3. Click **Open Saved Folder** to see the media and the original-post shortcut.

A saved carousel folder can look like this:

```text
Instagram-POST_SHORTCODE/
├── 01.jpg
├── 02.mp4
└── Original post.webloc
```

Links copied from a particular carousel slide still save the whole post. Saving the same post to the same folder again shows **Already saved** and lets you open the existing reference.

### If Instagram asks you to sign in

Choose **Chrome** or **Firefox** under **Instagram sign-in**. Click **Open Post in…** and confirm you can see the post while signed in, then return to the app and retry. With multiple profiles, the downloader uses the most recently modified cookie database for the selected browser. Chrome may show a macOS Keychain prompt.

If you already have a Netscape-format Instagram cookies file, set **Browser** to **None** and use **Choose Cookies File…**. Browser and file selections last until you quit the app.

## Project layout

| Path | What it contains |
| --- | --- |
| [InstagramReferences.swift](InstagramReferences.swift) | SwiftUI window, folder picker, sign-in options, and status messages |
| [ReferenceDownload.swift](ReferenceDownload.swift) | URL validation, gallery-dl integration, and safe publication of complete downloads |
| [Assets/](Assets/) | Original PNG artwork and the macOS icon |
| [build.sh](build.sh) | Local app build and signing |

## Contributing and license

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the local workflow and manual checks. The project is licensed under the [MIT License](LICENSE).
