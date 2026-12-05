# FMGFS vs Debian package benchmark

Both formats carried the identical `/usr/lib/chromium` directory tree (352,489,189 bytes). The DEB was built with `dpkg-deb` using zstd level 6. FMG v1 stores file payloads uncompressed and checks CRC32 during verification.

| Metric | FMG | DEB |
|---|---:|---:|
| Image size | 352,490,231 B | 126,301,872 B |
| Pack/build | 316.22 ms | 1,833.76 ms |
| Extraction median (3 runs) | 159.30 ms | 803.59 ms |
| Verification | 109.76 ms CRC scan | dpkg-deb extraction checks archive structure; no equivalent full independent payload audit measured |

FMG extracted about 5.0x faster in this warm-cache host test, but its image was about 2.79x larger because FMG v1 does not compress payloads. This is not an overall win: add optional per-file zstd compression before claiming FMG is a better package format. Package metadata was not counted in FMG; this is a payload-focused comparison, not a fully equivalent package-manager comparison.

Environment: Linux x86_64, Python reference FMG implementation, dpkg-deb 1.22.22, one host, warm filesystem cache. Not tested on PureDarwin/XNU or the Acer laptop.
