# Unofficial mixer for Audient iD interfaces (Audient ships no Linux app).
{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  cmake,
  pkg-config,
  glfw,
  libGL,
  libusb1,
  libx11,
  libxrandr,
  wayland,
  systemdLibs,
}:
let
  imgui = fetchzip {
    url = "https://github.com/ocornut/imgui/archive/refs/tags/v1.92.4.tar.gz";
    hash = "sha256-DyQ2fh749S41UFdLto7TtxsnBsd7CBzAUFq36LeZZ5Y=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "bid";
  version = "0.3.1";

  src = fetchFromGitHub {
    owner = "baakhoff";
    repo = "BiD";
    tag = "v${finalAttrs.version}";
    hash = "sha256-JEsq1sncKEexUbwE1ETTcBPiPls/EJQntnxnJXJP1hs=";
  };

  nativeBuildInputs = [
    cmake
    pkg-config
  ];
  buildInputs = [
    glfw
    libGL
    libusb1
    libx11
    libxrandr
    wayland
    systemdLibs
  ];
  cmakeFlags = [
    "-DFETCHCONTENT_SOURCE_DIR_IMGUI_EXTERNAL=${imgui}"
    "-DLIBUSB_INCLUDE_DIR=${lib.getDev libusb1}/include/libusb-1.0"
  ];

  meta = {
    description = "Unofficial Linux mixer for Audient iD interfaces";
    homepage = "https://github.com/baakhoff/BiD";
    license = lib.licenses.mit;
    mainProgram = "BiD";
    platforms = lib.platforms.linux;
  };
})
