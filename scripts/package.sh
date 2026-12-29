#!/bin/sh
# Builds the plugin and writes a Jellyfin-installable zip (meta.json + artifacts from build.yaml).
# Usage: sh scripts/package.sh [outdir]   (needs the .NET 10 SDK and python3 with PyYAML optional)
set -eu
cd "$(dirname "$0")/.."
out=${1:-dist}
pub=$(mktemp -d)
trap 'rm -rf "$pub"' EXIT
dotnet publish SSO-Auth/SSO-Auth.csproj -c Release -o "$pub" >/dev/null
mkdir -p "$out"
python3 - "$pub" "$out" <<'PY'
import datetime, json, re, sys, zipfile
pub, out = sys.argv[1:]
text = open("build.yaml").read()
def field(name):
    return re.search(rf'^{name}: "?([^"\n]*)"?$', text, re.M).group(1)
artifacts = re.findall(r'^  - "([^"]+)"$', text.split("artifacts:")[1].split("changelog:")[0], re.M)
version = field("version")
meta = {
    "category": field("category"), "guid": field("guid"), "name": field("name"),
    "overview": field("overview"), "owner": field("owner"), "targetAbi": field("targetAbi"),
    "version": version, "changelog": text.split("changelog: |")[1].strip().splitlines()[0].strip(),
    "description": "Authenticate users against an SSO provider (OpenID Connect or SAML).",
    "timestamp": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "status": "Active", "autoUpdate": False, "imagePath": "", "assemblies": [],
}
name = f"{out}/sso-authentication_{version}.zip"
with zipfile.ZipFile(name, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("meta.json", json.dumps(meta, indent=2))
    for a in artifacts:
        z.write(f"{pub}/{a}", a)
print(name)
PY
