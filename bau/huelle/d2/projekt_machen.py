"""Schreibt LoopTestKlein.xcodeproj. Das fertige Projekt liegt daneben, xcodebuild braucht dieses Skript nicht.

python3 projekt_machen.py              schreibt es neu (nach jeder neuen oder umbenannten Swift-Datei)
python3 projekt_machen.py --nur-sehen  schreibt nichts, Ausgang 1, wenn das Projekt nicht zu den Dateien passt
--huelle=<Ordner>  wo die Dateien der Huelle liegen, von hier aus. Im Projekt bei GitHub ist das ../../../Test
"""
import hashlib
import re
import sys
from pathlib import Path

HIER = Path(__file__).resolve().parent
NAME = "LoopTestKlein"
TESTS = NAME + "UITests"
KENNUNG = "test.mitlauf.klein"
AELTESTES_IOS = "17.6"      # Vertrag 7.1
SEITE = ["index.html", "seite.css", "seite.js"]
ARTEN = {".swift": "sourcecode.swift", ".m": "sourcecode.c.objc", ".html": "text.html", ".css": "text.css", ".js": "sourcecode.javascript"}

huelle = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--huelle=")), "../Mitlauf/Test")
nur_sehen = "--nur-sehen" in sys.argv


def kennung(*teile):
    """Bei jedem Lauf dieselbe, sonst waere das Projekt jedes Mal anders."""
    return hashlib.sha256("/".join(teile).encode()).hexdigest()[:24].upper()


def swift_in(ordner, ohne=()):
    dateien = sorted(p.name for p in (HIER / ordner).glob("*.swift") if p.name not in ohne)
    if not dateien:
        raise SystemExit(f"In {ordner} liegt keine Swift-Datei")
    return [f"{ordner}/{d}" for d in dateien]


def text(wert, tief=0):
    t = "\t" * tief
    if isinstance(wert, dict):
        return "{\n" + "".join(f"{t}\t{text(k)} = {text(v, tief + 1)};\n" for k, v in wert.items()) + t + "}"
    if isinstance(wert, list):
        return "(\n" + "".join(f"{t}\t{text(v, tief + 1)},\n" for v in wert) + t + ")"
    if re.fullmatch(r"[A-Za-z0-9_./]+", wert):
        return wert
    return '"' + wert.replace("\\", "\\\\").replace('"', '\\"') + '"'


objekte = {}


def neu(art, schluessel, /, **felder):
    k = kennung(art, schluessel)
    objekte[k] = {"isa": art, **felder}
    return k


def datei(pfad):
    return neu("PBXFileReference", pfad, lastKnownFileType=ARTEN[Path(pfad).suffix], name=Path(pfad).name, path=pfad, sourceTree="SOURCE_ROOT")


def einbau(ziel, pfad):
    return neu("PBXBuildFile", ziel + ":" + pfad, fileRef=datei(pfad))


def phase(art, ziel, dateien):
    return neu(art, ziel, buildActionMask="2147483647", files=dateien, runOnlyForDeploymentPostprocessing="0")


def einstellungen(name, gemeinsam, debug=None, release=None):
    listen = []
    for wie, mehr in (("Debug", debug or {}), ("Release", release or {})):
        listen.append(neu("XCBuildConfiguration", name + wie, buildSettings={**gemeinsam, **mehr}, name=wie))
    return neu("XCConfigurationList", name, buildConfigurations=listen, defaultConfigurationIsVisible="0", defaultConfigurationName="Debug")


# In Loop liegt TestTexte.swift bei den anderen Dateien in Mitlauf/Test, hier eine Kopie davon. Doppelt darf sie nicht hinein.
eigene_texte = (HIER / huelle / "TestTexte.swift").exists()
quellen = swift_in(huelle) + swift_in("App", ohne=["TestTexte.swift"] if eigene_texte else []) + swift_in("Gespielt")
testquellen = swift_in("UITests") + ["UITests/Fingerspiel.m"]
beilagen = [f"../../seite/app/{n}" for n in SEITE] + ["App/Drehbuch.js"]
for pfad in quellen + testquellen + beilagen + ["../../kern/Package.swift"]:
    if not (HIER / pfad).is_file():
        raise SystemExit(f"Fehlt: {pfad}")
doppelt = {Path(p).name for p in quellen if [Path(q).name for q in quellen].count(Path(p).name) > 1}
if doppelt:
    raise SystemExit(f"Zweimal derselbe Name, das nimmt Xcode nicht: {sorted(doppelt)}")

paket = neu("XCLocalSwiftPackageReference", "kern", relativePath="../../kern")
produkt = neu("XCSwiftPackageProductDependency", "Kern", productName="Kern")
app = neu("PBXFileReference", "app", explicitFileType="wrapper.application", includeInIndex="0", path=NAME + ".app", sourceTree="BUILT_PRODUCTS_DIR")
testbuendel = neu("PBXFileReference", "tests", explicitFileType="wrapper.cfbundle", includeInIndex="0", path=TESTS + ".xctest", sourceTree="BUILT_PRODUCTS_DIR")

gemeinsam = {
    "ALWAYS_SEARCH_USER_PATHS": "NO", "CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES", "COPY_PHASE_STRIP": "NO",
    "IPHONEOS_DEPLOYMENT_TARGET": AELTESTES_IOS, "SDKROOT": "iphoneos", "SWIFT_VERSION": "5.0", "TARGETED_DEVICE_FAMILY": "1",
    # Nur Simulator, darum ohne Team und ohne Profil
    "CODE_SIGN_IDENTITY": "-", "CODE_SIGN_STYLE": "Manual", "CODE_SIGNING_REQUIRED": "NO", "DEVELOPMENT_TEAM": "",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "TESTFASSUNG PRUEFBAU",
}
projektliste = einstellungen(
    "projekt", gemeinsam,
    debug={"DEBUG_INFORMATION_FORMAT": "dwarf", "ENABLE_TESTABILITY": "YES", "GCC_OPTIMIZATION_LEVEL": "0", "ONLY_ACTIVE_ARCH": "YES", "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
           "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG TESTFASSUNG PRUEFBAU"},
    release={"SWIFT_COMPILATION_MODE": "wholemodule"})
appliste = einstellungen("app", {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "", "CURRENT_PROJECT_VERSION": "1", "MARKETING_VERSION": "1.0", "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_KEY_CFBundleDisplayName": "Loop Test klein", "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation": "YES", "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"], "PRODUCT_BUNDLE_IDENTIFIER": KENNUNG, "PRODUCT_NAME": "$(TARGET_NAME)"})
testliste = einstellungen("tests", {
    "GENERATE_INFOPLIST_FILE": "YES", "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@loader_path/Frameworks"],
    "PRODUCT_BUNDLE_IDENTIFIER": KENNUNG + ".uitests", "PRODUCT_NAME": "$(TARGET_NAME)", "TEST_TARGET_NAME": NAME,
    # Damit die Tests in Swift Fingerspiel.m kennen
    "SWIFT_OBJC_BRIDGING_HEADER": "UITests/Fingerspiel.h"})

wurzel = kennung("PBXProject", "projekt")
appziel = neu(
    "PBXNativeTarget", NAME, buildConfigurationList=appliste,
    buildPhases=[
        phase("PBXSourcesBuildPhase", NAME, [einbau(NAME, p) for p in quellen]),
        phase("PBXFrameworksBuildPhase", NAME, [neu("PBXBuildFile", "Kern in App", productRef=produkt)]),
        phase("PBXResourcesBuildPhase", NAME, [einbau(NAME, p) for p in beilagen])],
    buildRules=[], dependencies=[], name=NAME, packageProductDependencies=[produkt], productName=NAME, productReference=app,
    productType="com.apple.product-type.application")
umweg = neu("PBXContainerItemProxy", "app", containerPortal=wurzel, proxyType="1", remoteGlobalIDString=appziel, remoteInfo=NAME)
testziel = neu(
    "PBXNativeTarget", TESTS, buildConfigurationList=testliste,
    buildPhases=[
        phase("PBXSourcesBuildPhase", TESTS, [einbau(TESTS, p) for p in testquellen]),
        phase("PBXFrameworksBuildPhase", TESTS, []), phase("PBXResourcesBuildPhase", TESTS, [])],
    buildRules=[], dependencies=[neu("PBXTargetDependency", "app", target=appziel, targetProxy=umweg)], name=TESTS, productName=TESTS,
    productReference=testbuendel, productType="com.apple.product-type.bundle.ui-testing")


def gruppe(name, kinder):
    return neu("PBXGroup", name, children=kinder, name=name, sourceTree="<group>")


produkte = gruppe("Products", [app, testbuendel])
hauptgruppe = neu("PBXGroup", "alles", children=[
    gruppe("Huelle", [datei(p) for p in quellen if p.startswith(huelle)]),
    gruppe("App", [datei(p) for p in quellen if not p.startswith(huelle)]),
    gruppe("Seite", [datei(p) for p in beilagen]), gruppe("UITests", [datei(p) for p in testquellen]), produkte], sourceTree="<group>")
objekte[wurzel] = {
    "isa": "PBXProject",
    "attributes": {"BuildIndependentTargetsInParallel": "1", "LastSwiftUpdateCheck": "2700", "LastUpgradeCheck": "2700",
                   "TargetAttributes": {appziel: {"CreatedOnToolsVersion": "27.0"}, testziel: {"CreatedOnToolsVersion": "27.0", "TestTargetID": appziel}}},
    "buildConfigurationList": projektliste, "compatibilityVersion": "Xcode 15.0", "developmentRegion": "de", "hasScannedForEncodings": "0",
    "knownRegions": ["de", "Base"], "mainGroup": hauptgruppe, "packageReferences": [paket], "productRefGroup": produkte,
    "projectDirPath": "", "projectRoot": "", "targets": [appziel, testziel]}
projekt = "// !$*UTF8*$!\n" + text({
    "archiveVersion": "1", "classes": {}, "objectVersion": "60",
    "objects": dict(sorted(objekte.items(), key=lambda p: (p[1]["isa"], p[0]))), "rootObject": wurzel}) + "\n"


def bezug(ziel, produktname, name):
    return (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ziel}" BuildableName="{produktname}" '
            f'BlueprintName="{name}" ReferencedContainer="container:{NAME}.xcodeproj"></BuildableReference>')


schema = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2700" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            {bezug(appziel, NAME + ".app", NAME)}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.PosixSpawn" shouldUseLaunchSchemeArgsEnv="NO">
      <Testables>
         <TestableReference skipped="NO" parallelizable="NO">
            {bezug(testziel, TESTS + ".xctest", TESTS)}
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         {bezug(appziel, NAME + ".app", NAME)}
      </BuildableProductRunnable>
   </LaunchAction>
</Scheme>
"""

ziele = {HIER / f"{NAME}.xcodeproj/project.pbxproj": projekt, HIER / f"{NAME}.xcodeproj/xcshareddata/xcschemes/{NAME}.xcscheme": schema}
if nur_sehen:
    falsch = [str(p.relative_to(HIER)) for p, inhalt in ziele.items() if not p.is_file() or p.read_text(encoding="utf-8").replace("\r\n", "\n") != inhalt]
    if falsch:
        raise SystemExit("Passt nicht zu den Dateien, zuerst projekt_machen.py: " + ", ".join(falsch))
    print(f"Das Projekt passt: {len(quellen)} Swift-Dateien, {len(beilagen)} Beilagen, {len(testquellen)} Testdateien")
    sys.exit()
for pfad, inhalt in ziele.items():
    pfad.parent.mkdir(parents=True, exist_ok=True)
    pfad.write_text(inhalt, encoding="utf-8", newline="\n")
print(f"Geschrieben: {len(quellen)} Swift-Dateien, {len(beilagen)} Beilagen, {len(testquellen)} Testdateien")
