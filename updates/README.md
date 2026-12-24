# Token Master signed update feed

Production endpoint: https://raw.githubusercontent.com/SkyyyyLiu/token-master/main/updates/appcast.xml

Sparkle 2.11.1 (MIT), pinned via SwiftPM. The only signing key used for public releases is the named Keychain item `TokenMaster.Release.20261224`; never export or commit the private key. `public-key.txt` contains the public key only. The isolated laboratory has a different bundle ID, signing key, and loopback feed. Its fixture code is compiled only with TOKEN_MASTER_UPDATE_LAB. The production build uses the pinned release public key and only the official HTTPS endpoint. Never publish a lab build, lab key, or lab feed.

- Increment `VERSION` and `BUILD_NUMBER` for every release (build numbers strictly increasing).
- Build `scripts/build_app.sh` to a fresh output path. The v1.2.0 bundle uses ad-hoc macOS code signing plus Sparkle Ed25519 archive/appcast signing, not Developer ID or Apple notarization. A future Developer ID release should be signed with that certificate and notarized with Apple; ad-hoc signing cannot promise a frictionless public update or persistent Keychain grant.
- Create the archive with `ditto -c -k --sequesterRsrc --keepParent "Token Master.app" "Token-Master-vX.Y.Z-arm64.zip"`.
- Use `python3 scripts/prepare_appcast.py ARCHIVE NEW_APPCAST --url https://github.com/SkyyyyLiu/token-master/releases/download/vX.Y.Z/Token-Master-vX.Y.Z-arm64.zip --account TokenMaster.Release.20261224 --previous-build N --notes "release notes"`. This validates the app in the ZIP, signs and verifies archive & feed; output is local only.
- After approval, publish a NEW stable GitHub release with its archive; verify exact asset digest and download. Only then commit/push the signed feed as `updates/appcast.xml`. Do not update old tags or publish the feed in advance. Do not edit signed XML after signing.
- User installation is explicit, not automatic. Sparkle schedules checks at no shorter than one hour; source pushes don't trigger updates. If the feed has an error or cannot be verified, the existing app remains usable. No Gatekeeper exceptions or privilege escalation are embedded.

See https://sparkle-project.org/documentation/ and https://sparkle-project.org/documentation/gentle-reminders/.
