# hyprlauncher with more space around everything, a home view, filters and a list of
# all apps, for which it has no settings. With preview, a build that only draws to
# an image (scripts/preview.sh).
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
      ../hyprtoolkit/textbox-padding.patch
      ../hyprtoolkit/keys-without-text.patch
    ];
  });
}).overrideAttrs
  (old: {
    patches =
      (old.patches or [ ])
      ++ [
        ./spacing.patch
        ./home.patch
        ./all-apps.patch
      ]
      ++ lib.optional preview ./preview.patch;
    buildInputs =
      old.buildInputs
      ++ lib.optionals preview [
        cairo
        libGL
      ];
  })
