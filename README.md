# QuicklookStephen

QLStephen is a set of Quick Look extensions that lets you view text files without their own dedicated Quick Look support. Files like:

    README
    INSTALL
    Capfile
    CHANGELOG
    package.json
    etc...

Go source files (`.go`) are shown with syntax highlighting and line numbers, in light or dark appearance to match the system.

Since version 2.0, QLStephen is an app that carries a Quick Look Preview Extension and a Thumbnail Extension. macOS 15 and later no longer load `.qlgenerator` plugins, which is what earlier versions were. It needs macOS 13 or later.

## Installation

### Compiling it yourself

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). Then run:

    make install

This builds the app, signs it, copies it to `~/Applications/QLStephen.app`, registers and enables both extensions, and resets Quick Look. It also removes an old `~/Library/QuickLook/QLStephen.qlgenerator` if there is one. To install somewhere else, set `INSTALL_DIR`:

    make install INSTALL_DIR=/Applications

Signing: Quick Look loads only signed extensions. The first build writes `Config/Local.xcconfig` with the team from the Apple Development certificate in your keychain. Without one, the build is signed to run locally only, and the extensions use the default size limit (see below). To pick a team yourself, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and edit it.

Other targets:

    make            # build only, into build/
    make test       # run the tests for the shared code (QLStephenCore)
    make uninstall  # remove the app and its extensions
    make package    # zip the built app

The Xcode project is generated from `project.yml`. Edit that, not `QLStephen.xcodeproj`, then run `make project` or `xcodegen generate`.

## Settings

### Maximum file size

To keep Quick Look fast, a preview shows only the start of a large file. The default is 100 KB. To change it, open QLStephen from Applications and set the limit there. The app and its extensions share the setting through an app group, so this needs a build signed with a team.

## Trouble?

If you’ve installed QLStephen but don’t see any changes:

- Check that both extensions are on: System Settings › General › Login Items & Extensions › Quick Look. Or, in the Terminal, run `pluginkit -m -i com.whomwah.quicklookstephen.preview`. A `+` at the start of the line means the extension is on.
- Make sure there is only one copy of QLStephen.app. A copy left in `build/` or in another folder can be picked instead; `make install` unregisters the one in `build/`.
- Run `qlmanage -r` and `qlmanage -r cache` to restart Quick Look and clear its thumbnail cache.
- Another app may declare its own type for `.go` files (some IDEs do). If so, Quick Look may send Go files to that app's previewer instead.
- Files that macOS already knows as plain text, such as `.txt` files or README files it recognises, go to the system's own previewer, not QLStephen.

## Why “QLStephen”?

Because I was listening to [Adam and Joe](http://www.bbc.co.uk/blogs/adamandjoe/2009/06/test-1.shtml) when I first wrote it.

## Authors

**Original author:** Duncan Robertson

Special thanks to the following people for submitting patches over the years:

* [Guillermo Ignacio Enriquez Gutierrez](https://github.com/nacho4d)
* [Rob Lourens](https://github.com/roblourens)
* [Avi Flax](https://github.com/aviflax)
* [Tony](https://github.com/Zearin)
* [Nicholas Hutchinson](https://github.com/nickhutchinson)

## Contributing

* Fork the project
* Send a pull request
* Don’t change the build number (I’ll do that when I release a new version)
