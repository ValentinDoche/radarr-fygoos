<div align="center">

<img src="package/ICON_256.PNG" width="96" alt="Radarr icon">

# Radarr for FygoOS

[Radarr](https://radarr.video), the movie collection manager, packaged natively for the FygoOS (fnOS) App Center.

[![Release](https://img.shields.io/github/v/release/ValentinDoche/radarr-fygoos?include_prereleases&label=release)](../../releases/latest)

<img src="docs/screenshots/hero.png" width="860" alt="Radarr running in a FygoOS window">

</div>

## Features

- **Opens in a FygoOS window** through the system gateway: no port to open, FygoOS login required, then Radarr's own login.
- **API for other apps on the NAS** at `http://127.0.0.1:<port>/app/radarr`, always on: Prowlarr, Overseerr and other apps connect to Radarr there.
- **Optional external access** on the same port, for other devices, remote access or a reverse proxy, and the choice to open the desktop icon in a FygoOS window or a new browser tab. Changes apply within 5 seconds.
- **No Docker**: the official Radarr release plus the shared FygoOS gateway. One package for ARM64 and x86-64.
- **Follows the FygoOS theme** when Radarr's theme is on **Auto** (the default).
- **Data in a `Radarr` shared folder**, visible in Files.
- **Updates through the package**: Radarr's built-in updater is replaced by the App Center. New Radarr releases are detected automatically and shipped as new packages.
- **Admin-only** desktop entry.

## Install

1. Download `radarr.fpk` from the [latest release](../../releases/latest), or [build it](#build).
2. In FygoOS, open **App Center → Manual install** and pick the file. The package is unsigned, so FygoOS shows a warning.
3. In **App Settings**, give Radarr access to your movie library and download folders.
4. Open **Radarr** from the desktop and set up a login.

<div align="center">
<img src="docs/screenshots/app-center-7.1.2-1.png" width="720" alt="Radarr installed in the FygoOS App Center">
</div>

## Port and external access

The desktop window uses the FygoOS gateway at `/app/radarr/`, so it needs no port. Radarr also has a port (default 7878), set in **App Settings → Settings → Edit**:

- **External access off**: the port only answers on the NAS itself. Other apps on the NAS use Radarr at `http://127.0.0.1:<port>/app/radarr`. In Prowlarr for FygoOS (**Settings → Apps → Radarr**), use `http://127.0.0.1:<port>/app/radarr` as Radarr server.
- **External access on**: other devices, remote access or a reverse proxy can reach Radarr on the port. You can then choose whether the desktop icon opens a FygoOS window or a new browser tab.

Radarr's URL base is `/app/radarr`; requests without it get it added, so `http://<NAS IP>:<port>/` works too.

<table>
  <tr>
    <td><img src="docs/screenshots/settings.png" alt="External access settings"></td>
    <td><img src="docs/screenshots/settings-general.png" alt="Gateway access path, admin only"></td>
  </tr>
  <tr>
    <td align="center"><sub>External access and port</sub></td>
    <td align="center"><sub>Gateway path, admin only</sub></td>
  </tr>
</table>

### Security

- The FygoOS window runs on the FygoOS origin: a flaw in Radarr's web UI could act with your FygoOS session. Radarr shows third-party content (indexer and metadata results), so a separate origin is safer: turn on External access and open Radarr in a new browser tab, or use a reverse proxy on its own subdomain with HTTPS. The gateway also enforces a Content-Security-Policy that blocks injected scripts, which reduces but does not remove the risk.
- The new browser tab is plain HTTP. Beyond your LAN, put HTTPS in front with a reverse proxy.
- Radarr's `config.xml` (with its API key) and database are in the `Radarr` shared folder: anyone who can open that folder in Files can read them.

## Updates

Radarr normally updates itself. Here the package sets the update mechanism to external, so Radarr shows that updates come from the App Center. A GitHub workflow checks for new Radarr releases every 8 hours and opens an issue when one is out.

## Build

Requirements: Go, Python 3, curl and [fnpack](https://developer.fnnas.com/docs/cli/fnpack/).

```bash
FNPACK=/path/to/fnpack ./build.sh
```

The script downloads the Radarr releases set in `build.sh` (`RADARR_VERSION`; the manifest holds its first three parts, as fnpack requires), checks each archive against the SHA-256 published by GitHub, compiles the gateway and packs `dist/radarr.fpk` (unsigned, for local install).

## How it works

Radarr can't listen on a Unix socket, which the FygoOS gateway needs. So Radarr listens on `127.0.0.1:47878` with URL base `/app/radarr`, and the shared gateway ([gateway-fygoos](https://github.com/ValentinDoche/gateway-fygoos)) forwards to it from the gateway socket and from the chosen port. Radarr itself is never exposed directly. The package holds both runtimes (`radarr-arm64/`, `radarr-amd64/`) and starts the one for the NAS.

| Path | Content |
|---|---|
| `src/go.mod` | Pins the [gateway-fygoos](https://github.com/ValentinDoche/gateway-fygoos) version that `build.sh` compiles. |
| `package/manifest` | App metadata. |
| `package/cmd/` | Lifecycle scripts. `main` starts, stops and checks Radarr and the gateway; the callbacks save the settings; uninstall can delete Radarr's data. |
| `package/wizard/` | Install, settings and uninstall forms. |
| `package/app/ui/config` | Desktop entry using the FygoOS gateway (`/app/radarr`). |
| `tests/integration.sh` | Installs and runs the built package, then checks the socket, port, External access and desktop entry. |
| `tools/fixperms.py` | Sets file owners and modes in the `.fpk` (needed when building on Windows). |

## Credits

[Radarr](https://github.com/Radarr/Radarr) by the Radarr team, GPL-3.0. This package ships the unmodified official release; its source is at https://github.com/Radarr/Radarr. The icon is Radarr's. This repository adds the FygoOS packaging.
