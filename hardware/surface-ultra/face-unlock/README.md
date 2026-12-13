# Optional IR unlock for the Omarchy lock screen

**Developer reference, disabled by default.** A local prototype using [Hiroyuki Ikegami’s Surface IR driver (@ikegam)](https://github.com/ikegam/surface-ultra-camera) unlocked one laptop in about two seconds. This portable version has had offline syntax and patch checks only. Spoof resistance and false acceptance rates are unknown. Four distinct frames do not establish liveness. Keep password unlock available.

[lock.patch](lock.patch) adds an explicit request to an Omarchy lock plugin. With the service enabled, press Enter on an empty password field to try IR. Typing or pressing Escape cancels a scan. Blanking, a sleep request, loss of the secure lock or a 4.8-second timeout also cancel it. The interface allows three attempts per lock.

[matcher.py](matcher.py) contains the in-memory matching logic. The kit ships no enrollment program, PAM rules, model files, photos or user templates. It never activates authentication or changes login, sudo or disk unlock.

## Review the UI in isolation

The patch targets [Omarchy dfd24371](https://github.com/omacom/omarchy/tree/dfd243718edfdef9ed68b83b43bc81b75a2f04ec/shell/plugins/lock). See [the upstream license](LICENSE.omarchy). Run from this directory as an ordinary user. Set `OMARCHY_SRC` to an existing checkout with that commit.

```sh
(
  set -eu
  : "${OMARCHY_SRC:?Set OMARCHY_SRC to your Omarchy checkout}"
  review=$(mktemp -d)
  printf 'Review directory %s\n' "$review"
  git -C "$OMARCHY_SRC" archive dfd243718edfdef9ed68b83b43bc81b75a2f04ec:shell/plugins/lock > "$review/source.tar"
  tar -xf "$review/source.tar" -C "$review"
  patch -d "$review" -p1 --batch --fuzz=0 --dry-run < lock.patch
  patch -d "$review" -p1 --batch --fuzz=0 < lock.patch
)
```

This leaves the installed lock screen untouched. The review copy still has the upstream plugin ID. Use a separate local plugin clone for any integration. Recheck the diff on Omarchy updates because the clone does not inherit fixes automatically.

## Integration contract

- Keep `faceServiceConfigured` false until a dedicated `omarchy-lock-face` service has been independently reviewed and provisioned. The UI expects a noninteractive result for the locked account. Errors, missing dependencies, timeouts and a busy camera must fail closed while preserving the original password path.
- Bind enrollment and verification to the authenticated local account. Protect template creation, replacement and deletion. Treat the 512-byte template as sensitive biometric data. Never send it to a terminal, log, repository or network service.
- Capture a fresh 30-frame burst from the Surface IR sensor at 592 × 600, packed 8-bit GREY. Close the RGB camera first because the two share a capture path. Keep frames in memory only. Never accept arbitrary images or vectors from the lock screen as proof of identity.
- Use NumPy and OpenCV with trusted YuNet and SFace models. Configure YuNet for 592 × 600 with a score threshold of 0.75. Pass the raw burst and initialized models to `extract`. During deliberate enrollment use `encode`. For verification call `match` with the protected template and fresh features. Reject every exception.
- Before relying on the integration, verify password recovery independently, including with the camera unavailable. To revert, re-enable the bundled `omarchy.lock` plugin from an unlocked desktop. Remove any dedicated service and local template separately.

The prototype pinned these model files by SHA-256.

| Model | SHA-256 |
| --- | --- |
| `face_detection_yunet_2023mar.onnx` | `8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4` |
| `face_recognition_sface_2021dec.onnx` | `0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79` |
