# Changelog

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
