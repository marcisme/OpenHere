# OpenHere

Do you use Spaces/Mission Control on your Mac?

Do you get frustrated when you open a web link, and you get switched to a
different Space or the link silently opens in a new browser tab in a different
Space?

Me too.

`OpenHere` ensures that web links are opened in the current Space.

## How It Works

`OpenHere` is set to the deafult web browser, so it will receive any links that
are opened. When links are opened, `OpenHere` uses the Accessibility APIs to see
if there is a browser window in the current Space. If there isn't, it will open
a new browser window. The link is then opened in a new tab in your chosen
browser. Browser interaction uses the AppleScript scripting bridge.

## Installation

* Download the DMG for the latest
  [release](https://github.com/marcisme/OpenHere/releases)
* Open the disk image
* Drag `OpenHere` into your `Applications` folder
* Launch `OpenHere`. It shows a banner until it has the permission it needs
* Open `System Settings` > `Privacy & Security` > `System & App Protection
  Override`, click `+` and choose `OpenHere.app`. It only needs to control the
  browser you want links opened with, so select that browser and set it to
  always allow. (Before macOS 27.3, enable `OpenHere.app` in the list under
  `Accessibility` or `Device Control and Data Access` instead.)
* Go back to `OpenHere`. The banner turns green and goes away
* Select the browser you want links opened with
* Click the `Set OpenHere as Default Browser` button
* Click `Use OpenHere`
* Open a link to verify it opens in your desired browser

You can check for updates via the `OpenHere` > `Check for Updates...` menu item.

## Building

You need Xcode 27.3 or later.

* Create `Config/Local.xcconfig` with your own Apple development team:
  `DEVELOPMENT_TEAM = XXXXXXXXXX`
* Open `OpenHere.xcodeproj` in Xcode and build the `OpenHere` scheme
* Copy the signed `OpenHere.app` into your `Applications` folder and continue
  with the permission steps under [Installation](#installation)

Sign the app before granting access. macOS ties the permission to the code
signature, so an unsigned build can lose it with every rebuild.

## Testing

Run the unit tests in Xcode with `Product` > `Test`, or in Terminal:

```
xcodebuild test -project OpenHere.xcodeproj -scheme OpenHere -destination 'platform=macOS'
```

They need no development team and do not open a browser. Permissions, Spaces and
real browsers have to be checked by hand. For each browser you use:

1. Without the permission, launch `OpenHere`: the banner names the right pane in
   System Settings. Grant the permission: the banner goes away.
2. With no browser window in the current Space, open a link: it opens in a new
   window in this Space.
3. With a browser window in the current Space, open a link: it opens in a new
   tab of that window.
4. Quit the browser and open a link: the browser launches and shows the link.
5. Double-click an HTML file in Finder: it opens like a link.
6. Allow only one browser, then select another one in `OpenHere`: the banner
   comes back.

## Features

* Open links and HTML files in the current Space
* Prevent window activation when opening several links in a row

## Usage

You should now be able to open links as you do normally, and they should always
open in the current Space.

If you want to change which browser `OpenHere` forwards links to or check for
updates, launch `OpenHere` directly.

![Select Browser](/images/select-browser.png)

If you decide `OpenHere` isn't for you, you can restore your preferred default
browser by selecting it in `System Settings` > `Desktop & Dock` > `Default web
browser`.

## Supported Browsers

Currents versions of the following should work.

* Safari
* Safari Technology Preview
* Chrome

## Privacy

`OpenHere` does not and will never log anything about the URLs that it opens.

You can walk through the entire execution path from where the [link open event
is handled](/OpenHere/AppDelegate.swift#L154-L175), to the [general
browser handling](/OpenHere/BrowserManager.swift#L108-L124), to the
browser-specific handling for [Chrome](/OpenHere/Browsers/Chrome.m),
[Safari](/OpenHere/Browsers/Safari.m) and [Safari Technology
Preview](/OpenHere/Browsers/SafariTechnologyPreview.m).

The only third party framework in use is [Sparkle 2](https://sparkle-project.org),
which provides the auto update functionality.

## Contributions

Please [open an issue](https://github.com/marcisme/OpenHere/issues/new) to discuss any potential changes.

## License

`OpenHere` is released under the [GPL](/LICENSE) license.

## Attribution

AppleScript, Mission Control, and Spaces are trademarks of Apple Inc.,
registered in the U.S. and other countries.

