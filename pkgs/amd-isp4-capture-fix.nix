# AMD ISP4 webcam driver rebuilt out of tree with two pending upstream fixes, so
# the kernel itself stays in the binary cache. Installed under updates/, which
# depmod prefers over the in-tree module. Drop each patch once it is in the kernel:
#   deadlock:    https://lore.kernel.org/all/20261028-isp4-start-stream-deadlock-v1-1-babd80273148@proton.me/
#   keep-format: https://lore.kernel.org/all/20261201-isp4-start-stream-deadlock-v3-1-21b41d0448d7@gmail.com/
{ stdenv, kernel, kernelModuleMakeFlags }:
stdenv.mkDerivation {
  pname = "amd-isp4-capture-fix";
  inherit (kernel) version src;

  unpackPhase = ''
    tar xf $src --strip-components=1 --wildcards '*/drivers/media/platform/amd/isp4/*'
  '';
  patches = [
    ./amd-isp4-capture-deadlock.patch
    ./amd-isp4-capture-keep-format.patch
  ];

  nativeBuildInputs = kernel.moduleBuildDependencies;
  makeFlags = kernelModuleMakeFlags ++ [
    "-C"
    "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    "M=$(NIX_BUILD_TOP)/drivers/media/platform/amd/isp4"
    "CONFIG_VIDEO_AMD_ISP4_CAPTURE=m"
  ];
  buildFlags = [ "modules" ];
  installFlags = [
    "INSTALL_MOD_PATH=${placeholder "out"}"
    "INSTALL_MOD_DIR=updates"
  ];
  installTargets = [ "modules_install" ];
}
