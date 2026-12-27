# Temporary copy of qmk-udev-rules from nixpkgs master. Delete it and use
# hardware.keyboard.qmk.enable once 26.11 has version 0.1.23 or newer:
# https://github.com/NixOS/nixpkgs/pull/607710
{
  lib,
  stdenv,
  fetchFromGitHub,
  udevCheckHook,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "qmk-udev-rules";
  version = "0.1.23";

  src = fetchFromGitHub {
    owner = "qmk";
    repo = "qmk_udev";
    tag = "v${finalAttrs.version}";
    hash = "sha256-LpyYjngahl4ws0e8l3cSYiPc23Okiq1uhff/oAj9uMo=";
  };

  nativeBuildInputs = [ udevCheckHook ];

  makeFlags = [ "PREFIX=${placeholder "out"}" ];

  postInstall = ''
    substituteInPlace $out/lib/udev/rules.d/50-qmk.rules \
      --replace-fail 'qmk_id %S%p' "$out/lib/udev/qmk_id %S%p"
  '';

  doInstallCheck = true;

  meta = {
    homepage = "https://github.com/qmk/qmk_udev";
    description = "Official QMK udev rules and udev helper program";
    platforms = lib.platforms.linux;
    license = lib.licenses.gpl2Only;
  };
})
