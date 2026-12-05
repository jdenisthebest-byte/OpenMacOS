# CoreGraphics named grayscale constructor

The add-on asks the existing CoreGraphics/Onyx2D backend for its named
Gamma 2.2 grayscale color space, constructs the color with normalized
gray/alpha components, and returns a native retained color. It does not
approximate this with device RGB, replace the compositor, or add font
smoothing or workspace management. Nonfinite inputs fail.
The exact stock PureDarwin CoreGraphics library must be obtained from the
lab image and placed in `upstream/GuestCoreGraphics`.
