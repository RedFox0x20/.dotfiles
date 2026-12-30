# hyprlauncher with more space around everything, a home view and filters, for
# which it has no settings. With preview, a build that only draws to an image
# (scripts/preview.sh).
{
  lib,
  hyprlauncher,
  hyprtoolkit,
  cairo,
  libGL,
  preview ? false,
}:

(hyprlauncher.override {
  hyprtoolkit = hyprtoolkit.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./hyprtoolkit-textbox-padding.patch
      ./hyprtoolkit-keys-without-text.patch
    ];
  });
}).overrideAttrs
  (old: {
    patches =
      (old.patches or [ ])
      ++ [
        ./hyprlauncher-spacing.patch
        ./hyprlauncher-home.patch
      ]
      ++ lib.optional preview ./hyprlauncher-preview.patch;
    buildInputs =
      old.buildInputs
      ++ lib.optionals preview [
        cairo
        libGL
      ];
  })
