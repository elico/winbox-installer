# winbox-installer

[![build](https://github.com/elico/winbox-installer/actions/workflows/build.yml/badge.svg)](https://github.com/elico/winbox-installer/actions/workflows/build.yml)

A Windows installer for MikroTik [WinBox](https://mikrotik.com/download/winbox) that also makes `winbox://` and `mt://` links work. Click a link in a browser, wiki, ticket or monitoring page, and WinBox opens and connects to that router.

```
winbox://10.0.0.1
mt://router1.example.com:8292
```

This is an independent project. It is not made or supported by MikroTik.

## Install

Requires 64-bit Windows and administrator rights.

1. Download `winbox-tools-setup.exe` from the [latest release](https://github.com/elico/winbox-installer/releases/latest).
2. Run it. The installer is not signed, so Windows SmartScreen may show a warning.

To check the download, compare its hash with `SHA256SUMS` from the same release:

```powershell
Get-FileHash .\winbox-tools-setup.exe -Algorithm SHA256
```

### Silent install

```bat
winbox-tools-setup.exe /S
winbox-tools-setup.exe /S /D=C:\Tools\winbox
```

`/D=` must be the last option, without quotes even if the path contains spaces.

### What it does

- Installs WinBox and the link handler to `C:\Program Files\winbox`
- Registers the `winbox://` and `mt://` links for all users
- Adds the install folder to the system `PATH`
- Adds Start Menu shortcuts and an entry in the Windows list of installed apps

Running a newer installer upgrades in place and keeps the install folder and handler choice. Uninstalling removes everything listed above.

### Go or C handler

The installer includes two builds of the link handler, and you pick one during setup. They behave the same, so the default is fine for most people.

| Handler | Size | Notes |
| --- | --- | --- |
| Go | a few MB | Default |
| C | under 100 KB | Smaller, no other difference in use |

## Link format

```
winbox://[user[:password]@]host[:port]
```

| Part | Rules |
| --- | --- |
| scheme | `winbox://` or `mt://` |
| host | Required. A hostname or IPv4 address. IPv6 and MAC addresses are not supported. |
| port | Optional, `8291` by default |
| user, password | Optional. Passed to WinBox only when the link contains both; a user name on its own is ignored. |

| Link | Opens |
| --- | --- |
| `winbox://10.0.0.1` | `10.0.0.1:8291` |
| `mt://router1.example.com:8292` | `router1.example.com:8292` |
| `winbox://admin:secret@10.0.0.1` | `10.0.0.1:8291`, logging in as `admin` |
| `winbox://admin:p%40ss@10.0.0.1` | The same, with the password `p@ss` |

Special characters in the user name or password can be percent-encoded, for example `%40` for `@` and `%3A` for `:`. A `:` in the user name must be encoded.

> **Security:** a password in a link is stored as plain text wherever the link is saved, including browser history, and is visible in the WinBox command line while it runs. Leave it out of links you share.

The handler also works from a command prompt:

```bat
connect-to-mt-64.exe -url winbox://10.0.0.1
```

## Build

You need `make`, Docker, `wget` and `unzip`. The compilers and NSIS run in Docker containers.

```sh
make installer
```

This compiles both handlers and writes `dist/winbox-tools-setup.exe`.

| Target | Does |
| --- | --- |
| `make installer` | Builds both handlers and the installer |
| `make build-c` | Builds only the C handler |
| `make build-go` | Builds only the Go handler |
| `make update-winbox` | Downloads the WinBox version named in `vars/current` into `src/` |
| `make clean` | Removes `dist/` and the built handlers |

### Update WinBox

1. Put the new version number in `vars/current`.
2. Run `make update-winbox`.
3. Check that `src/WinBox.exe` really is the new version (Properties → Details).
4. Run `make installer`, then commit `vars/current` and `src/`.

The version shown in the Windows list of installed apps comes from `vars/current`, so the two must match.

## Release

GitHub Actions builds every push to `master` and every pull request, then installs and uninstalls the result on Windows. Pushing a tag that starts with `v` also publishes a release, if those tests pass:

```sh
git tag v1.2.3
git push origin v1.2.3
```

## Repository layout

| Path | Contents |
| --- | --- |
| `src/connect-to-mt.go` | Link handler in Go |
| `src/connect-to-mt.c` | Link handler in C |
| `src/connect-to-mt.ps1` | PowerShell version. Installed, but not registered for links. |
| `src/installer.nsi` | NSIS installer script |
| `src/path.nsh` | Safe editing of the system `PATH` |
| `src/WinBox.exe` | The WinBox version that gets packaged |
| `vars/current` | WinBox version number |
| `Dockerfile.*` | Build images for C, Go and NSIS |
| `.github/workflows/build.yml` | Build, test and release workflow |

## Trademarks

WinBox and MikroTik are trademarks of MikroTik. `WinBox.exe` is MikroTik's software and is covered by its own licence terms.
