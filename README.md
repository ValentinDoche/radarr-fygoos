<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/icon-dark.png">
  <img src="package/ICON_256.PNG" width="96" alt="Radarr icon">
</picture>

# Radarr for FygoOS

[Radarr](https://radarr.video) finds the movies you want with an indexer, sends them to a download client and sorts them into your library. This package installs it on FygoOS (fnOS), without Docker.

[![Release](https://img.shields.io/github/v/release/ValentinDoche/radarr-fygoos?label=release)](../../releases/latest)
[![Support me on Ko-fi](https://img.shields.io/badge/Ko--fi-Support_me-2EA44F?logo=kofi&logoColor=white)](https://ko-fi.com/valentindoche/donate)

<img src="docs/screenshots/hero-7.1.2-4.png" width="860" alt="Radarr running in a FygoOS window">

</div>

## Features

- Opens in a window on the FygoOS desktop, for administrators.
- Closed to your network by default.
- Can be opened to other devices if you want.
- Follows the light or dark theme of FygoOS, when Radarr's theme is on **Auto** (the default).
- Works on ARM64 and x86-64 NAS, with the same package.
- Keeps its data in a `Radarr` shared folder, visible in Files. If Radarr does not start or opens empty, that folder may be missing: check its disk and its name, then restart Radarr.

## Install

You need **FygoOS 1.2.1010 or later** (System Settings → Device Information shows your version).

Radarr does not download anything by itself. You also need:

- a download client, for example [qBittorrent](https://github.com/ValentinDoche/qbittorrent-fygoos);
- at least one indexer, a site where Radarr searches for movies. [Prowlarr](https://github.com/ValentinDoche/prowlarr-fygoos) manages your indexers in one place.

1. Download `radarr.fpk` from the [latest release](../../releases/latest).
2. In FygoOS, open **App Center → Manual Install** and pick the file. FygoOS shows a warning because the package is not signed. The form then asks for **External access** and **Port**: keep the defaults.
3. In **System Settings → Apps → Radarr → Accessible files**, give Radarr access to your movie library and download folders.
4. Open **Radarr** from the desktop and set up a login.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/install-7.1.2-4.png" alt="Install form"></td>
    <td width="50%"><img src="docs/screenshots/app-center-7.1.2-4.png" alt="Radarr in the App Center"></td>
  </tr>
  <tr>
    <td align="center"><sub>Install form</sub></td>
    <td align="center"><sub>Radarr in the App Center</sub></td>
  </tr>
</table>

## Who can open Radarr

After the install, only FygoOS administrators can open Radarr, from the desktop. Nothing is open on your network.

To open it from other devices, turn on **External access** in **System Settings → Apps → Radarr → Settings → Edit**. Then go to `http://<NAS IP>:7878`, for example `http://192.168.1.20:7878`, and sign in to Radarr.

| | External access off | External access on |
|---|---|---|
| FygoOS desktop | Yes | Yes |
| Other apps on the NAS, at `http://127.0.0.1:7878` | Yes | Yes |
| Other devices on your network | No | Yes |

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/settings-7.1.2-4.png" alt="External access and port"></td>
    <td width="50%"><img src="docs/screenshots/settings-general-7.1.2-4.png" alt="Address in FygoOS, no port"></td>
  </tr>
  <tr>
    <td align="center"><sub>External access and port</sub></td>
    <td align="center"><sub>Address in FygoOS, no port</sub></td>
  </tr>
</table>

### Other settings

You find these in **System Settings → Apps → Radarr → Settings → Edit** too:

- **Port**: 7878 by default. Change it if another app already uses it.
- **Desktop icon opens**: a FygoOS window, or a new browser tab. The tab only works with External access on.

### Connecting Prowlarr

In Prowlarr, open **Settings → Apps**, add Radarr and enter `http://127.0.0.1:7878` as **Radarr Server**.

### Security

- Port 7878 uses HTTP, without encryption. To use Radarr from the internet, put a reverse proxy with HTTPS in front of it.
- The FygoOS window shares its address with FygoOS, so a security flaw in Radarr could reach your FygoOS session. Radarr also shows content from other sites (indexers, movie information). The package blocks injected scripts to reduce this risk. Opening Radarr in a new browser tab avoids it.
- The `Radarr` shared folder contains Radarr's API key and database. Only share it with people you trust.

## Updates

Install the new `.fpk` over the old one: your data stays. Radarr's own updater is turned off.

To be told about new versions, choose **Watch → Custom → Releases** at the top of this page on GitHub.

## For developers

### Build

You need Go, Python 3, curl and [fnpack](https://developer.fnnas.com/docs/cli/fnpack/).

```bash
FNPACK=/path/to/fnpack ./build.sh
```

The result is `dist/radarr.fpk`. The script downloads the official Radarr version set in `build.sh` (`RADARR_VERSION`), checks it and adds the gateway.

### How it works

Two programs run on the NAS:

1. **Radarr**, on port 47878. This port only answers on the NAS itself, even with External access on.
2. **The gateway** ([gateway-fygoos](https://github.com/ValentinDoche/gateway-fygoos)), which receives the visits from the FygoOS window and from the Radarr port, and passes them to Radarr.

FygoOS serves the app under `/app/radarr`, which is set as Radarr's URL base. On port 7878, the gateway adds `/app/radarr` by itself.

| Path | Content |
|---|---|
| `package/` | What FygoOS installs: app details, start and stop scripts, settings forms, icons. |
| `src/go.mod` | The gateway version. |
| `tests/integration.sh` | Installs and runs the package, then checks it. |
| `tools/` | Scripts used by `build.sh`. |

## Credits

[Radarr](https://github.com/Radarr/Radarr) is made by the Radarr team (GPL-3.0 license), and so is the icon. This package contains the unmodified official release; its source code is at https://github.com/Radarr/Radarr. This repository only adds what FygoOS needs.
