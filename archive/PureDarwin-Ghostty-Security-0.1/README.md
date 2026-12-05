# PureDarwin Ghostty Security checkpoint (Intel x86-64)

Experimental Apple Security compatibility for Sparkle 2.9.6's **legacy DSA
verification path**, intended for a disposable PureDarwin 26.5 (25F74) test
image. This is not a general-purpose Security replacement and is not an
installer. Never replace the Security framework on macOS or use this
checkpoint as a policy for signing new updates. Sparkle's modern Ed25519 and
code-signing policy are not changed.

Provides the ten missing symbols identified in the original Sparkle image.
Uses LibTomCrypt and LibTomMath to validate an OpenSSL/X.509 DSA public key and
verify a DER DSA signature over SHA-1 of a stream. The supported legacy key
shape is 1024/160 DSA. Wrong keys, invalid signatures, unsupported algorithms,
malformed key encodings, incomplete transform chains, and stream failures
do not succeed. The patch does not sign files, install updates, modify Ghostty
or Sparkle, or substitute success-returning stubs for verification. The
overlay delegates all other symbols to the existing PureDarwin Security
binary. SecItemImport here is a narrow public DSA import, not a general
keychain import. The overlay and tests do not make claims about the full
updater, the host system, or the Acer.

## Reproduce the build

Use matching lab sysroot and LLVM 19. Set CLANG, LD64, PD_SDKROOT, and
BASE_SECURITY (the original, unsigned exact PureDarwin Security Mach-O
binary at Versions/A/Security). Extract both upstream archives from the
upstream directory there. Run build-crypto.sh and then build-darwin.sh.
The linker re-exports all existing symbols via the relocated copy of
stock Security. Only the stock binary's install-name field changes;
relocate-base.py refuses signed or unsupported inputs. The stock binary
and sysroot are not bundled. The full staged overlay needs both generated
Security and relocated libSecurityBase.dylib, not just the overlay in
the ZIP. Test-stage scripts are for the existing disposable lab image.

The fixture files contain only manufactured data, public keys, and a
signature. The private fixture keys were destroyed after local generation.
An independent OpenSSL signing/verifying run checked the fixture inputs.
See Evidence for the guest's independent verification and launch transcript.

## Primary sources

- [Sparkle 2.9.6 verifier](https://github.com/sparkle-project/Sparkle/blob/2.9.6/Autoupdate/SUSignatureVerifier.m)
- [Apple Security Transforms](https://developer.apple.com/documentation/security/security-transforms)
- [LibTomCrypt 1.18.2](https://github.com/libtom/libtomcrypt/tree/v1.18.2)
- [LibTomMath 1.3.0](https://github.com/libtom/libtommath/tree/v1.3.0)
