#!/usr/bin/env python3
"""Regenerates an Xcode project from the source folders.

    make_xcodeproj.py          NepalGold.xcodeproj     (macOS)
    make_xcodeproj.py --ios    NepalGoldiOS.xcodeproj  (iPhone)
"""
import glob, os, sys

IOS = "--ios" in sys.argv

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
objects, n = [], 0

def new(body):
    global n
    n += 1
    oid = f"A1{n:022X}"
    objects.append(f"\t\t{oid} = {{{body}}};")
    return oid

def lst(items):
    return "(" + "".join(f"{i}, " for i in items) + ")"

def fileref(path):
    return new(f'isa = PBXFileReference; path = "{path}"; sourceTree = SOURCE_ROOT;')

def group(name, children):
    return new(f'isa = PBXGroup; name = "{name}"; sourceTree = "<group>"; children = {lst(children)};')

APP_DIR = "iOS/App" if IOS else "App"
# The iPhone widget compiles the same Swift as the Mac one, with its own Info.plist.
refs = {d: {p: fileref(p) for p in sorted(glob.glob(f"{d}/*"))} for d in ("Shared", APP_DIR, "Widget")}
ASSETS = "App/Assets.xcassets"  # the app icon, used by both platforms
if ASSETS not in refs[APP_DIR]:
    refs[APP_DIR][ASSETS] = fileref(ASSETS)
app_product = new('isa = PBXFileReference; explicitFileType = wrapper.application; path = NepalGold.app; sourceTree = BUILT_PRODUCTS_DIR;')
ext_product = new('isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; path = NepalGoldWidget.appex; sourceTree = BUILT_PRODUCTS_DIR;')
products = new(f'isa = PBXGroup; name = Products; sourceTree = "<group>"; children = {lst([app_product, ext_product])};')
main = new(f'isa = PBXGroup; sourceTree = "<group>"; children = {lst([group(d, r.values()) for d, r in refs.items()] + [products])};')

def configs(settings):
    ids = []
    for name in ("Debug", "Release"):
        s = dict(settings)
        if name == "Debug" and "SDKROOT" in s:
            s.update(SWIFT_OPTIMIZATION_LEVEL="-Onone", ONLY_ACTIVE_ARCH="YES")
        body = "".join(f'{k} = "{v}"; ' for k, v in s.items())
        ids.append(new(f"isa = XCBuildConfiguration; name = {name}; buildSettings = {{{body}}};"))
    return new(f"isa = XCConfigurationList; buildConfigurations = {lst(ids)}; defaultConfigurationName = Release;")

def sources(dirs):
    files = [new(f"isa = PBXBuildFile; fileRef = {r};") for d in dirs for p, r in refs[d].items() if p.endswith(".swift")]
    return new(f"isa = PBXSourcesBuildPhase; files = {lst(files)};")

def target(name, folder, product, ptype, bundle_id, plist, ent, phases, deps, extra):
    settings = {
        "PRODUCT_NAME": name, "PRODUCT_BUNDLE_IDENTIFIER": bundle_id,
        "INFOPLIST_FILE": plist, "CODE_SIGN_STYLE": "Automatic", **extra,
    }
    if IOS:
        settings.update(TARGETED_DEVICE_FAMILY="1",
                        LD_RUNPATH_SEARCH_PATHS="$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks")
    else:
        settings.update(CODE_SIGN_ENTITLEMENTS=f"{folder}/{ent}", CODE_SIGN_IDENTITY="-")
    return new(f'isa = PBXNativeTarget; name = {name}; productName = {name}; productReference = {product}; '
               f'productType = "{ptype}"; buildConfigurationList = {configs(settings)}; '
               f'buildPhases = {lst([sources(["Shared", folder])] + phases)}; buildRules = (); dependencies = {lst(deps)};')

# A free Apple ID needs a bundle ID nobody else has registered.
BUNDLE = "com.signx09.nepalgold" if IOS else "com.nepalgold.app"
ext = target("NepalGoldWidget", "Widget", ext_product, "com.apple.product-type.app-extension",
             BUNDLE + ".widget", "iOS/Widget/Info.plist" if IOS else "Widget/Info.plist",
             "NepalGoldWidget.entitlements", [], [],
             {"APPLICATION_EXTENSION_API_ONLY": "YES", "SKIP_INSTALL": "YES"})

project_id = "A1FFFFFFFFFFFFFFFFFFFFFF"
proxy = new(f"isa = PBXContainerItemProxy; containerPortal = {project_id}; proxyType = 1; remoteGlobalIDString = {ext}; remoteInfo = NepalGoldWidget;")
dep = new(f"isa = PBXTargetDependency; target = {ext}; targetProxy = {proxy};")
embed_file = new(f"isa = PBXBuildFile; fileRef = {ext_product}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }};")
embed = new(f'isa = PBXCopyFilesBuildPhase; name = "Embed Extensions"; dstPath = ""; dstSubfolderSpec = 13; files = {lst([embed_file])};')
icon_file = new(f"isa = PBXBuildFile; fileRef = {refs[APP_DIR][ASSETS]};")
resources = new(f"isa = PBXResourcesBuildPhase; files = {lst([icon_file])};")
app = target("NepalGold", APP_DIR, app_product, "com.apple.product-type.application",
             BUNDLE, f"{APP_DIR}/Info.plist", "NepalGold.entitlements", [resources, embed], [dep],
             {"ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon"})

platform = ({"SDKROOT": "iphoneos", "IPHONEOS_DEPLOYMENT_TARGET": "17.0"} if IOS
            else {"SDKROOT": "macosx", "MACOSX_DEPLOYMENT_TARGET": "14.0"})
proj_configs = configs({**platform, "SWIFT_VERSION": "5.0"})
objects.append(f"\t\t{project_id} = {{isa = PBXProject; buildConfigurationList = {proj_configs}; "
               f"mainGroup = {main}; productRefGroup = {products}; targets = {lst([app, ext])}; "
               f'projectDirPath = ""; projectRoot = ""; compatibilityVersion = "Xcode 14.0";}};')

project = "NepalGoldiOS.xcodeproj" if IOS else "NepalGold.xcodeproj"
os.makedirs(project, exist_ok=True)
with open(f"{project}/project.pbxproj", "w") as f:
    f.write("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tobjectVersion = 56;\n\tclasses = {};\n\tobjects = {\n"
            + "\n".join(objects) + f"\n\t}};\n\trootObject = {project_id};\n}}\n")
