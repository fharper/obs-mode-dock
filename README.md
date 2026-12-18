# The Switcheroo

An OBS Studio dock with one button per recording mode. Clicking a button switches OBS to the profile and the scene that share the button's name, so changing from a tutorial setup to a vertical shorts setup is one click instead of two menus.

The plugin ships with two modes, `Tutorials` and `Shorts`.

## Heads-up

I didn't write this code, and I haven't reviewed it. It was written entirely by an AI coding agent, to solve one very specific problem in my own setup. It works for me, but that's the only guarantee I can give, so read it before you run it.

I'm sharing it because it might be useful to someone else, and putting useful things online is still something I care about.

Since it's built around my own needs, I may not merge pull requests, especially ones that take it in a different direction. Suggestions and issues are still welcome: if something is broken or there's a better way to do it, I'd like to know. And if you need it to work differently, fork it and make it yours.

## Requirements

- A Mac with Apple silicon, on macOS 13 or later
- [OBS Studio](https://obsproject.com) 33.0.3, installed in `/Applications`
- Xcode Command Line Tools (`xcode-select --install`), for `clang++`, `git` and `codesign`

## Set up OBS

For each mode, OBS needs both of these, named exactly like the mode:

1. A profile (**Profile > New**). This holds the output settings, such as a 1920x1080 canvas for `Tutorials` and 1080x1920 for `Shorts`.
2. A scene in your scene collection.

Names are case-sensitive.

## Build

```sh
git clone https://github.com/fharper/the-switcheroo.git
cd the-switcheroo
./build.sh
```

The first run downloads the headers the plugin compiles against into `vendor/`: the OBS 33.0.1 sources, Qt 6.11.1 from [obs-deps](https://github.com/obsproject/obs-deps) (checked against a SHA-256 hash) and [SIMD Everywhere](https://github.com/simd-everywhere/simde). That's about 50 MB, fetched once. The plugin then links against the libraries inside `OBS.app`, so it always matches the OBS you run.

The result is `build/the-switcheroo.plugin`.

## Install

Quit OBS, then copy the plugin into your OBS plugins folder:

```sh
mkdir -p ~/Library/Application\ Support/obs-studio/plugins
cp -R build/the-switcheroo.plugin ~/Library/Application\ Support/obs-studio/plugins/
```

Start OBS and open **Docks > The Switcheroo**. The dock opens floating; drag it wherever you want it.

## Change the modes

The buttons come from one line in `src/the-switcheroo.cpp`:

```cpp
static const char *MODES[] = {"Tutorials", "Shorts"};
```

Edit the list, run `./build.sh` again and reinstall. Each name needs a matching profile and scene in OBS.

## Troubleshooting

If a button does nothing, check the OBS log (**Help > Log Files > View Current Log**) for lines starting with `[the-switcheroo]`:

- `Could not switch to profile '<name>'`: most likely no profile with that exact name.
- `No scene named '<name>'`: no scene with that exact name in the current scene collection.
- `Switched to '<name>'`: both worked.

## Release a new version

Set `VERSION` in `build.sh` to the new version, following [semantic versioning](https://semver.org), and commit it. Then push a tag with the same name, and GitHub builds the plugin and publishes the release:

```sh
git tag 1.2.0
git push origin 1.2.0
```
