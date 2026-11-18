{ lib, rustPlatform, fetchFromGitHub }:

rustPlatform.buildRustPackage {
  pname = "odf";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "jcsaaddupuy";
    repo = "oidc-device-flow";
    rev = "b460fe39b97629d8ce06237eb57a499c54e4ba26";
    hash = "sha256-YQDXXRmZegqk1MkxHkmFcgPdPX+lVA6au9lR1editbg=";
  };

  cargoHash = "sha256-RptO2RFB0hoGojFWNwHcmA6KrfNc3uwzCYHYLCKjAP8=";

  meta = {
    description = "OIDC device flow token manager for command-line tools";
    homepage = "https://github.com/jcsaaddupuy/oidc-device-flow";
    license = lib.licenses.mit;
    mainProgram = "odf";
    platforms = lib.platforms.unix;
  };
}
