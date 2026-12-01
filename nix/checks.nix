# media-store's checks; the flake adds e2ee-store's beside them (as e2ee-store-*: the backend's Rust suite among them):
#
# - web-unit: the frontend's Node unit tests, against the web package, so with the SDK it ships.
# - e2e-playback, e2e-upload, e2e-library, e2e-loudness: the browser tests, on e2ee-store's harness. The backend
#   package behind socat (as the iroh shim reaches it) serves the web package; Chromium with a PRF-capable virtual
#   authenticator plays a track through the Service Worker. A sandboxed build, not a VM: it needs no network.
# - vm: the NixOS module (`module`) in a VM: e2ee-store's instance test (the service, the socket's access control,
#   the admin wrapper and the sandbox) on the `media-store` instance, plus that the media library is what it serves.
#   A minimal machine, like e2ee-store's own VM tests: they verify the program, not a host.
{
  pkgs,
  backend,
  sdk,
  web,
  instanceTest,
  module,
}:
let
  inherit (pkgs) lib;
  fileset = lib.fileset;
  static = "${web}/share/media-store/web";

  unitTests = fileset.toSource {
    root = ../web/test/unit;
    fileset = ../web/test/unit;
  };

  e2eTests = fileset.toSource {
    root = ../web/test/e2e;
    fileset = ../web/test/e2e;
  };

  python = pkgs.python3.withPackages (p: [ p.playwright ]);

  browserTest =
    name: script:
    pkgs.runCommand "media-store-${name}"
      {
        nativeBuildInputs = [
          python
          pkgs.chromium
          pkgs.socat
        ];
        BACKEND_BIN = lib.getExe backend;
        STATIC_DIR = static;
        PYTHONPATH = "${sdk}/share/e2ee-store/testing";
        PYTHONDONTWRITEBYTECODE = "1";
        # Chromium looks for fonts even headless; without a config it warns on every start.
        FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };
      }
      ''
        export HOME="$TMPDIR"
        python ${e2eTests}/${script}
        touch "$out"
      '';
in
{
  # The tests find the app relative to themselves (../../public), so rebuild that layout.
  web-unit =
    pkgs.runCommand "media-store-web-unit"
      {
        nativeBuildInputs = [ pkgs.nodejs ];
      }
      ''
        mkdir -p web/test
        cp -r ${static} web/public
        cp -r ${unitTests} web/test/unit
        cd web
        node --test "test/unit/**/*.test.js"
        touch "$out"
      '';

  e2e-playback = browserTest "e2e-playback" "test_playback.py";
  e2e-upload = browserTest "e2e-upload" "test_upload.py";
  e2e-library = browserTest "e2e-library" "test_library.py";
  e2e-loudness = browserTest "e2e-loudness" "test_loudness.py";

  vm = instanceTest {
    inherit pkgs;
    instance = "media-store";
    machineModules = [
      module
      { services.media-store.enable = true; }
    ];
    extraTestScript = ''
      with subtest("the media library is served"):
          assert "<title>Media</title>" in get("/", CLIENT)
    '';
  };
}
