# PureDarwin FMGFS browser diagnostics and DEB comparison

This add-on records a failed Chromium page-render smoke test without masking it, adds a safe session preflight harness, and compares FMG payload packaging/extraction with a DEB containing the same Chromium file tree.

The actual browser page-render failure remains unresolved in this container. The blocker is an incomplete session environment (system D-Bus and Fontconfig), not proven PureDarwin renderer behavior. Re-run `chromium-page-smoke.sh` inside a complete graphical session. Do not use `--no-sandbox` to force it through.

See `benchmark-notes.md` and `benchmark-fmg-vs-deb.json` for measured results and limitations.
