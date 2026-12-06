# Switch Default Apps

Switch Default Apps is a macOS utility for choosing which apps open your files and links. Search for an extension like `.pdf`, a link like `tg://`, or an installed app like Telegram.

## Install

Requires macOS 14 or later. The current prebuilt preview targets Apple Silicon.

1. Download the ZIP from this repository’s **Releases** page, if a preview is available.
2. Unzip it, move **Switch Default Apps.app** to **Applications**, and open it.

The preview is ad-hoc signed. If macOS blocks the first launch, see [Apple’s instructions for opening an app from an unidentified developer](https://support.apple.com/en-us/102445). You can also build it locally from source.

## Build from source

You’ll need a Swift 6 toolchain and the macOS SDK, available with Xcode 16 or later. Clone this repository or download its source, then run the following from the project directory in Terminal.

```sh
./scripts/build-app.sh
```

The script prints the path to the finished `Switch Default Apps.app` under `.build`. Open that bundle or move it to **Applications**. It includes the **Do Nothing** helper. The script ad-hoc signs both bundles, so local builds work without a Developer ID certificate.

## Change a default

1. Search at the top of the window or use **Internet**, **URL Schemes**, **File Types**, or **Applications** in the sidebar.
2. Select the association and choose an app under **Open With**.
3. Click **Set Default** and approve the change if macOS prompts you.

Use **Choose File…** to look up a type from a sample file. Use **URL Schemes → Add Scheme…** to save a scheme that’s missing from the list. Adding a scheme leaves the current macOS default in place.

### Ignore a URL scheme

For a scheme that already has a default handler, click **Do Nothing…** and confirm. The bundled helper receives links for that scheme, discards them without logging their contents, and quits. Use **Restore [app name]** to switch back. The app remembers the previous handler across restarts.

## Packaging a release

Package only the `.app` bundle. Before creating a public ZIP, strip debug symbols from the main executable and the helper with `strip -S` to remove build paths that can contain your local username. Strip on a copy of the bundle, then sign the helper first and the enclosing app second. Verify with `codesign --verify --deep --strict` before archiving. The local build script leaves debug symbols in place.
