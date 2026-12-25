# Changelog

## 7.1.2-7

Radarr 7.1.2.11103 ([upstream release notes](https://github.com/Radarr/Radarr/releases/tag/v7.1.2.11103)).

### Fixes

- The "Desktop icon opens" setting is removed: the desktop icon always opens the FygoOS window. On FygoOS 1.2.1202 the choice did not change what the icon opens. With External access on, Radarr still opens in a browser at the NAS address followed by the port. ([7695708](https://github.com/ValentinDoche/radarr-fygoos/commit/7695708))

### Core

- gateway-fygoos v1.4.1: the waiting page reloads by itself until Radarr answers. ([bcea8bf](https://github.com/ValentinDoche/radarr-fygoos/commit/bcea8bf))

## 7.1.2-5

Radarr 7.1.2.11103 ([upstream release notes](https://github.com/Radarr/Radarr/releases/tag/v7.1.2.11103)).

### Fixes

- Radarr no longer starts on an empty database when its shared folder is missing: the start is refused with a message that says what to check. ([3f09358](https://github.com/ValentinDoche/radarr-fygoos/commit/3f09358))
- A shared folder path that ends with a slash is recognised at start. ([3f09358](https://github.com/ValentinDoche/radarr-fygoos/commit/3f09358))

## 7.1.2-4

Radarr 7.1.2.11103 ([upstream release notes](https://github.com/Radarr/Radarr/releases/tag/v7.1.2.11103)).

### Fixes

- Uninstalling with "Delete it" also empties a data folder that sits behind a link, and says so when it deletes nothing. ([40d56b4](https://github.com/ValentinDoche/radarr-fygoos/commit/40d56b4))
- The uninstall form says that deleting empties the Radarr shared folder, movies included. ([be26f9f](https://github.com/ValentinDoche/radarr-fygoos/commit/be26f9f))
- Radarr starts even when it needs more than a minute: the window shows a waiting page until it answers. ([e762799](https://github.com/ValentinDoche/radarr-fygoos/commit/e762799))
- After an update, a Radarr still running from the old version is stopped and started again. ([e762799](https://github.com/ValentinDoche/radarr-fygoos/commit/e762799))
- The waiting page and the start errors say what to do next. ([a539270](https://github.com/ValentinDoche/radarr-fygoos/commit/a539270))
- The saved port is kept when the settings form does not send one. ([08d5cec](https://github.com/ValentinDoche/radarr-fygoos/commit/08d5cec))
- Install form: shorter tips and a help text under each field. ([c78f78b](https://github.com/ValentinDoche/radarr-fygoos/commit/c78f78b))
- Settings form: "New browser tab" says it needs External access, and the port comes with an example address. ([0ec63c7](https://github.com/ValentinDoche/radarr-fygoos/commit/0ec63c7))
- Radarr's update notice points to the releases page and says to install the new .fpk. ([9858e5d](https://github.com/ValentinDoche/radarr-fygoos/commit/9858e5d))

### Core

- gateway-fygoos v1.2.1, a security update: GET and HEAD requests that carry a body are refused. ([936fdb2](https://github.com/ValentinDoche/radarr-fygoos/commit/936fdb2))

### CI/CD

- The FygoOS test and the gateway update come from ci-fygoos. ([2c6ef87](https://github.com/ValentinDoche/radarr-fygoos/commit/2c6ef87))
- The test suite covers uninstalling, a slow start, a port change, refused ports and the desktop entry after an upgrade. ([ba1145e](https://github.com/ValentinDoche/radarr-fygoos/commit/ba1145e))
- Scripts keep LF line endings in every checkout. ([3459642](https://github.com/ValentinDoche/radarr-fygoos/commit/3459642))

## 7.1.2-3

Radarr 7.1.2.11103 ([upstream release notes](https://github.com/Radarr/Radarr/releases/tag/v7.1.2.11103)).

### Fixes

- Installation on FygoOS 1.2.1010, which refused the package. ([92fc2c2](https://github.com/ValentinDoche/radarr-fygoos/commit/92fc2c2))
- External access is shown as off in the install form when it is off. ([92fc2c2](https://github.com/ValentinDoche/radarr-fygoos/commit/92fc2c2))
- The login page opens in the FygoOS window when FygoOS is reached through another port. ([f5992c6](https://github.com/ValentinDoche/radarr-fygoos/commit/f5992c6))

### CI/CD

- Releases are published only after an install, an upgrade and a new install on FygoOS. ([8f8bee6](https://github.com/ValentinDoche/radarr-fygoos/commit/8f8bee6))
- Preview releases are replaced by direct releases. ([8f8bee6](https://github.com/ValentinDoche/radarr-fygoos/commit/8f8bee6))
- gateway-fygoos is pinned and kept up to date automatically. ([3628def](https://github.com/ValentinDoche/radarr-fygoos/commit/3628def))
