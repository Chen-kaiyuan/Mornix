#!/usr/bin/env python3
"""Generate Mornix.xcodeproj/project.pbxproj from the on-disk source tree.

Re-run after adding, removing or moving any file:
    python3 scripts/gen-project.py

Format: objectVersion 56 with explicit PBXFileReference / PBXBuildFile
(the same layout as a Xcode-written project at this objectVersion).

Folder -> target ownership rules
--------------------------------
  Mornix/**/*.swift                 -> Mornix (App)      Sources
  Mornix/Resources/** (non-.swift) -> Mornix (App)      Resources
                                      (Assets.xcassets, *.xcstrings, ...)
  MornixWidgets/**                  -> MornixWidgets     Sources / Resources
  MornixTests/**                    -> MornixTests       Sources / Resources
  MornixUITests/**                  -> MornixUITests     Sources / Resources
  docs/, scripts/                   -> not part of any target

Shared with the widget extension (an extension is its own target and does not
see the app's sources): the pure design-token files under Mornix/DesignSystem/
and the asset catalog Mornix/Resources/Assets.xcassets are compiled into both
Mornix and MornixWidgets, so the widget can use the same MxColor / MxFont.
Mornix/Resources/InfoPlist.xcstrings is shared too (2026-12-27): it carries
CFBundleDisplayName in three languages, and without it the built
MornixWidgets.appex has no display name at all — App Store Connect refuses the
upload with "Info.plist does not contain a CFBundleDisplayName" (the first
upload attempt of 1.0 (1) failed on exactly that).

Embedding the widget
--------------------
The app has a Copy Files build phase with dstSubfolderSpec = 13 (Products
Directory) and an EMPTY dstPath, so the appex lands at
Mornix.app/PlugIns/MornixWidgets.appex (Xcode routes extension products into
PlugIns automatically). With dstPath = "PlugIns" the product ends up nested at
Mornix.app/PlugIns/PlugIns/MornixWidgets.appex, which the system ignores.

`*.xcassets` is referenced as a single file reference.  Hidden files,
`.gitkeep` placeholders, Python bytecode (`__pycache__/`, `*.pyc`, `*.pyo`)
and raster images (the screenshot matrices under docs/) are skipped.

Object IDs are derived from a stable hash of the object's name, so the
generated file is deterministic and diff-friendly across runs.

ENABLE_ADS switch
-----------------
The ad placeholder is on by default in Debug and Release. It is driven by the
build setting `MX_ADS` (1 = on, 0 = off) through
`SWIFT_ACTIVE_COMPILATION_CONDITIONS = ... $(MX_ADS_$(MX_ADS))`, where
`MX_ADS_1 = ENABLE_ADS` and `MX_ADS_0` is empty. Turn it off with:

    xcodebuild ... MX_ADS=0

Do NOT override SWIFT_ACTIVE_COMPILATION_CONDITIONS on the command line to
turn it off: `SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited)'` leaves
`-DENABLE_ADS` in place (the project-level definition is the top of the
inheritance chain, so there is nothing "inherited" to fall back to).

Local, per-machine build overrides (Debug only)
-----------------------------------------------
`Config/Debug.xcconfig` is the base configuration of the project's Debug
configuration ONLY (Release has no base configuration, so nothing in it can
reach a Release build). It contains a single optional include:

    #include? "../Mornix.xcodeproj/xcuserdata/Local.xcconfig"

`#include?` skips a missing file, so a checkout without a local file builds
exactly as before. The local file lives under `xcuserdata/`, which .gitignore
already excludes, so it is never committed. Its template is
`Config/Local.xcconfig.example`. On a machine whose nested `sandbox-exec` is
disabled (see the M0 report, deviation 1) it must contain:

    OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox

which lets Xcode's own Run / Test actions build without passing the flag on a
command line.

Do NOT give Release a base configuration that includes the same Local.xcconfig
(M8 stage A, item 2 — evaluated and rejected). `#include?` is all-or-nothing:
that file holds BOTH `DEVELOPMENT_TEAM` and `OTHER_SWIFT_FLAGS = $(inherited)
-disable-sandbox`, so a `Config/Release.xcconfig` with the same include makes a
Release (store) build compile with `-disable-sandbox` too. Verified with
`xcodebuild -configuration Release -showBuildSettings -xcconfig <probe>`: both
settings appear in Release.

Release team id (2026-12-27, the route the M8 report left open)
---------------------------------------------------------------
Archive builds the Release configuration, and a Release with no
`DEVELOPMENT_TEAM` fails to sign ("Signing for "Mornix" requires a development
team" — the first Archive attempt of 2026-12-27). So Release now has its own
base configuration, `Config/Release.xcconfig`, which includes ONE separate
optional local file:

    #include? "../Mornix.xcodeproj/xcuserdata/Local-Release.xcconfig"

That file is to contain `DEVELOPMENT_TEAM` and nothing else — never the
sandbox flag, which is what keeps it out of the store build. The check that it
stays that way is `scripts/check-release-config.py` (run it after touching
either file); `Config/Local-Release.xcconfig.example` is the template.
Selecting a team in Xcode's Signing & Capabilities still rewrites
project.pbxproj; that rewrite is reverted before every commit (AGENT-GUIDE,
M8 "本机事实"), which is why the team must also come from this file.

String extraction is off
------------------------
`SWIFT_EMIT_LOC_STRINGS` is NO on every target. Both string catalogs are
written by hand / by `gen-strings.py`; the app resolves its text through its
own `mx` lookups and never calls `String(localized:)`. With the setting on,
Xcode's build-time extraction rewrote both catalogs on 2026-12-27: it marked
169 of the 170 hand-written keys `stale` and added nine keys of its own
("Alarm", "Pause", "0", "%@%@%@", …). Turning it off changes no built string
and stops Xcode from editing files it does not own.

Swift packages (M11)
--------------------
The app target links `GoogleMobileAds` and `GoogleUserMessagingPlatform`, the
two products of the Google Mobile Ads Swift package (`PACKAGE_REFERENCES`).
That package depends on the UMP package itself, so UMP is not declared here
as a second remote: it arrives transitively, and the app links its product.

The object layout is the one Xcode writes for a package dependency:

  XCRemoteSwiftPackageReference   one per remote, listed in the project's
                                 `packageReferences`
  XCSwiftPackageProductDependency one per linked product, listed in the
                                 target's `packageProductDependencies`
  PBXBuildFile (productRef)       one per linked product, in the target's
                                 Frameworks phase

This generator cannot resolve the packages (see RESOLVED_PINS): it writes
`project.xcworkspace/xcshareddata/swiftpm/Package.resolved` from the pinned
table, so that a fresh checkout resolves without a network round trip on the
machine that ran the generator.

That file is NOT committed (project owner, 2026-12-26; `project.xcworkspace/`
is untracked and only its `xcuserdata` is ignored). The consequence is
deliberate: a clone that has not run this generator resolves the packages from
the `minimumVersion` in PACKAGE_REFERENCES and may pick up a newer release
than RESOLVED_PINS names. Run the generator after cloning to get the pinned
versions; the pinned table, not the file, is what travels with the repository.
"""

import hashlib
import os

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_DIR = os.path.join(REPO_ROOT, "Mornix.xcodeproj")
PBXPROJ_PATH = os.path.join(PROJECT_DIR, "project.pbxproj")

SWIFT_VERSION = "6.0"
DEPLOYMENT_TARGET = "26.0"

# App files that are also compiled into the widget extension (see the header):
# the three pure token files and the asset catalog. AdBannerView and
# MxPageScaffold are app views and stay out of the widget.
#
# M2 (brief §3.1 ⑤): the Live Activity is rendered by the widget extension, in
# another process, so it must decode `AlarmAttributes<MornixAlarmMetadata>`
# itself — the metadata type and the intents named in the alarm configuration
# are therefore compiled into both targets. Neither may depend on any other
# app type (no `AlarmRecord`, no `MxAppLanguage`): every string the widget
# shows is resolved by the app before scheduling and carried in the metadata.
SHARED_WITH_WIDGET_PREFIX = "Mornix/DesignSystem/"
SHARED_WITH_WIDGET_NAMES = {"MxColor.swift", "MxFont.swift", "MxSpacing.swift"}
SHARED_WITH_WIDGET_FILES = {
    "Mornix/Resources/Assets.xcassets",
    # CFBundleDisplayName for the widget, in three languages. Without it the
    # appex ships with no display name and App Store Connect rejects the upload.
    "Mornix/Resources/InfoPlist.xcstrings",
    "Mornix/Core/Models/MornixAlarmMetadata.swift",
    "Mornix/Core/Scheduling/AlarmIntents.swift",
}

# key -> (product name, product type, bundle id)
#
# The bundle ids are the app's real ones (2026-12-25, release prep): the
# developer's domain `mornix.xyz` reversed, with `app` as the last part so that
# a second product on the same domain gets its own last part. Not a placeholder.
# The App Store Connect record is created under the app's id and cannot be
# changed afterwards, so the extension and the two test bundles keep their
# suffixes under it.
# Changing the app's id here is not enough on its own. Outside this file and
# the generated `project.pbxproj` it was quoted in 26 more places (2026-12-25):
# the `Logger` subsystems in 6 app source files (7 places), 3 comments in 2 UI
# test files, AGENT-GUIDE (2), and 11 scripts under `scripts/` (14) — the 10
# capture scripts' `BUNDLE_ID=` and `whose-app.sh`'s default argument. Find
# them with `git grep --untracked -n 'xyz\.mornix\.app' -- . ':!docs'` before
# changing it (`--untracked` because a new source file is invisible to plain
# `git grep` until it is added). Leave `docs/reports/` alone: those lines
# record what the id was at the time.
TARGETS = [
    ("Mornix", "Mornix.app", "com.apple.product-type.application", "xyz.mornix.app"),
    ("MornixWidgets", "MornixWidgets.appex", "com.apple.product-type.app-extension",
     "xyz.mornix.app.widgets"),
    ("MornixTests", "MornixTests.xctest", "com.apple.product-type.bundle.unit-test",
     "xyz.mornix.app.tests"),
    ("MornixUITests", "MornixUITests.xctest", "com.apple.product-type.bundle.ui-testing",
     "xyz.mornix.app.uitests"),
]

PRODUCT_FILE_TYPES = {
    "Mornix": "wrapper.application",
    "MornixWidgets": "wrapper.app-extension",
    "MornixTests": "wrapper.cfbundle",
    "MornixUITests": "wrapper.cfbundle",
}

FILE_TYPES = {
    ".swift": "sourcecode.swift",
    ".xcstrings": "text.json.xcstrings",
    ".plist": "text.plist.xml",
    ".strings": "text.plist.strings",
    ".json": "text.json",
    ".png": "image.png",
    ".caf": "audio.xcaf",
    ".md": "net.daringfireball.markdown",
    ".xcconfig": "text.xcconfig",
}

# Build-setting files. `Config/Debug.xcconfig` and `Config/Release.xcconfig` are
# the base configurations of the project's Debug and Release configurations (see
# the header); each holds one optional `#include?` of a local file under
# `xcuserdata/` that is never committed. The two `.example` templates are
# listed for navigation only. None of them belongs to a target.
BASE_CONFIG_DIR = "Config"
BASE_CONFIG_FILE = "Config/Debug.xcconfig"
RELEASE_CONFIG_FILE = "Config/Release.xcconfig"
LOCAL_CONFIG_PATH = "Mornix.xcodeproj/xcuserdata/Local.xcconfig"
LOCAL_RELEASE_CONFIG_PATH = "Mornix.xcodeproj/xcuserdata/Local-Release.xcconfig"

# ---- Swift packages (M11) -------------------------------------------------
# The Google Mobile Ads SDK, by Swift Package Manager (Google's recommended
# route for iOS). Products are linked by the app target ONLY: the ad SDK is
# never linked into the widget extension (which shows no ads and must stay
# small), nor into the test targets — they run inside the host app, which
# links them. A test that names an SDK type needs its own `import
# GoogleMobileAds` under `#if ENABLE_ADS`: imports are not transitive, so
# `@testable import Mornix` does not reach a module Mornix merely imports.
PACKAGE_REFERENCES = [
    # (repository URL, minimum version, [product names linked by the app])
    ("https://github.com/googleads/swift-package-manager-google-mobile-ads.git",
     "13.13.0",
     ["GoogleMobileAds", "GoogleUserMessagingPlatform"]),
]

# What `swift package resolve` pinned for the packages above on 2026-12-24.
# Xcode needs this file to resolve without a network round trip; the
# generator writes it (see the header). Re-pin after bumping a minimum
# version: run `swift package --disable-sandbox resolve` on a scratch
# `Package.swift` that declares the same dependency and copy the result here.
# The UMP package is listed because the ads package depends on it.
RESOLVED_PINS = [
    # (identity, location, revision, version)
    ("swift-package-manager-google-mobile-ads",
     "https://github.com/googleads/swift-package-manager-google-mobile-ads.git",
     "1e305d74a0edcc8d74f7f2cae7a267e36d722ca2", "13.13.0"),
    ("swift-package-manager-google-user-messaging-platform",
     "https://github.com/googleads/swift-package-manager-google-user-messaging-platform.git",
     "13b248eaa73b7826f0efb1bcf455e251d65ecb1b", "3.1.0"),
]
PACKAGE_RESOLVED_PATH = os.path.join(
    PROJECT_DIR, "project.xcworkspace", "xcshareddata", "swiftpm", "Package.resolved")

# The one target that links the packages.
PACKAGE_TARGET = "Mornix"


# ---------------------------------------------------------------------------
# Deterministic 24-hex object IDs
# ---------------------------------------------------------------------------

_seen_ids = {}


def oid(name):
    h = hashlib.sha1(name.encode("utf-8")).hexdigest()[:24].upper()
    if h in _seen_ids and _seen_ids[h] != name:
        raise RuntimeError(f"object id collision: {name} vs {_seen_ids[h]}")
    _seen_ids[h] = name
    return h


def file_type(path):
    if path.endswith(".xcassets"):
        return "folder.assetcatalog"
    return FILE_TYPES.get(os.path.splitext(path)[1], "text")


def scan_files(folder):
    """Return sorted repo-relative paths of all files under `folder`.

    Hidden files, `.gitkeep`, Python bytecode (`__pycache__/`, `*.pyc`) and
    raster images are skipped.  `*.xcassets` is returned as a single entry and
    not descended into.
    """
    found = []
    base = os.path.join(REPO_ROOT, folder)
    if not os.path.isdir(base):
        return found
    for root, dirs, files in os.walk(base):
        # Never descend into Python bytecode caches: they are per-machine
        # artefacts (.gitignore excludes them) and must not become file refs.
        dirs[:] = sorted(d for d in dirs if d != "__pycache__")
        if os.path.basename(root).endswith(".xcassets"):
            found.append(os.path.relpath(root, REPO_ROOT))
            dirs[:] = []
            continue
        for f in sorted(files):
            if f.startswith(".") or f == "Info.plist":
                # Info.plist is consumed by INFOPLIST_FILE, never a resource.
                continue
            if os.path.splitext(f)[1].lower() in (".png", ".jpg", ".jpeg", ".pyc", ".pyo"):
                # Screenshot matrices under docs/ are report artefacts, not
                # project files; listing them would bloat the project file.
                continue
            found.append(os.path.relpath(os.path.join(root, f), REPO_ROOT))
    return sorted(found)


# ---------------------------------------------------------------------------
# pbxproj value formatting
# ---------------------------------------------------------------------------

def fmt(value):
    """Format a build-setting value the way Xcode does."""
    if isinstance(value, bool):
        return "YES" if value else "NO"
    if isinstance(value, int):
        return str(value)
    text = str(value)
    # Values that are safe to emit unquoted (matches Xcode's own output).
    if text.lstrip("-").replace(".", "", 1).isdigit():
        return text
    if any(ch in text for ch in " ()\"'\\=;,/$") or text == "":
        return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'
    return text


def settings_block(settings, indent="\t\t\t\t"):
    lines = []
    for name, value in settings:
        if isinstance(value, (list, tuple)):
            if not value:
                continue
            lines.append(f"{indent}{name} = (")
            for v in value:
                lines.append(f"{indent}\t{fmt(v)},")
            lines.append(f"{indent});")
        else:
            lines.append(f"{indent}{name} = {fmt(value)};")
    return "\n".join(lines) + "\n"


def ref(ident, comment):
    return f"{ident} /* {comment} */"


# ---------------------------------------------------------------------------
# Main generation
# ---------------------------------------------------------------------------

def generate():
    project_id = oid("project")
    main_group = oid("group:<main>")
    products_group = oid("group:Products")

    file_refs = {}      # repo path -> id
    build_files = []    # (id, comment, file_ref_id, file_comment, phase_attrs or None)
    groups = {}         # dir -> id
    target_ids = {}
    phase_ids = {}
    cfg_ids = {}

    # ---- file references -------------------------------------------------
    for key, _, _, _ in TARGETS:
        for path in scan_files(key):
            file_refs[path] = oid("file:" + path)
    for extra in ("docs", "scripts", BASE_CONFIG_DIR):
        for path in scan_files(extra):
            file_refs[path] = oid("file:" + path)
    for required in (BASE_CONFIG_FILE, RELEASE_CONFIG_FILE):
        if required not in file_refs:
            raise RuntimeError(f"{required} is missing; it must be committed")

    # ---- groups ----------------------------------------------------------
    dirs = set()
    for path in file_refs:
        d = os.path.dirname(path)
        while d:
            dirs.add(d)
            d = os.path.dirname(d)
    for d in sorted(dirs):
        groups[d] = oid("group:" + d)

    # ---- build files -----------------------------------------------------
    sources = {k: [] for k, _, _, _ in TARGETS}
    resources = {k: [] for k, _, _, _ in TARGETS}
    for key, _, _, _ in TARGETS:
        for path in scan_files(key):
            name = os.path.basename(path)
            phase = "Sources" if path.endswith(".swift") else "Resources"
            # A file can belong to several targets; the widget extension
            # compiles the shared design tokens (not the app's features).
            owners = [key]
            if key == "Mornix" and (
                (path.startswith(SHARED_WITH_WIDGET_PREFIX) and name in SHARED_WITH_WIDGET_NAMES)
                or path in SHARED_WITH_WIDGET_FILES
            ):
                owners.append("MornixWidgets")
            for owner in owners:
                bid = oid(f"build:{owner}:{path}")
                build_files.append((bid, f"{name} in {phase}", file_refs[path], name, None))
                (sources if phase == "Sources" else resources)[owner].append((bid, f"{name} in {phase}"))

    widget_product = oid("product:MornixWidgets")
    embed_build = oid("build:Mornix:embed:MornixWidgets.appex")
    build_files.append((embed_build, "MornixWidgets.appex in Embed Foundation Extensions",
                        widget_product, "MornixWidgets.appex", ["CodeSignOnCopy"]))

    # ---- Swift packages (see PACKAGE_REFERENCES) ---------------------------
    # product dependency ids, in PACKAGE_REFERENCES order, for the target.
    package_products = []
    for repo_url, _min, products in PACKAGE_REFERENCES:
        ref_id = oid(f"package:{repo_url}")
        for product in products:
            prod_id = oid(f"package-product:{PACKAGE_TARGET}:{repo_url}:{product}")
            package_products.append((ref_id, repo_url, product, prod_id))
    # One PBXBuildFile per linked product, in the target's Frameworks phase.
    # The "file" it references is the product dependency, not a file ref, so
    # it is kept apart from `build_files` (whose entries all carry a fileRef).
    package_builds = []
    for _ref_id, repo_url, product, prod_id in package_products:
        package_builds.append((oid(f"package-build:{PACKAGE_TARGET}:{repo_url}:{product}"),
                               f"{product} in Frameworks", prod_id, product))

    # ---- phases, targets, configurations ---------------------------------
    out = []  # (section, id, text)

    def emit(section, ident, text):
        out.append((section, ident, text))

    for key, product_name, product_type, bundle_id in TARGETS:
        target_ids[key] = oid("target:" + key)
        phase_ids[key] = {
            "Sources": oid(f"phase:{key}:Sources"),
            "Resources": oid(f"phase:{key}:Resources"),
            "Frameworks": oid(f"phase:{key}:Frameworks"),
        }
        for cfg in ("Debug", "Release"):
            cfg_ids[(key, cfg)] = oid(f"cfg:{key}:{cfg}")

    embed_phase = oid("phase:Mornix:Embed")
    # Explicit target dependencies. Both test targets depend on the app: the
    # unit-test target links against it (TEST_HOST / BUNDLE_LOADER) and imports
    # its module, the UI-test target drives it (TEST_TARGET_NAME). Without the
    # dependency the build system may start compiling the tests before the
    # app's module exists, which fails on an empty DerivedData with
    # "Unable to resolve module dependency: 'Mornix'".
    DEPENDS_ON = {
        "Mornix": "MornixWidgets",
        "MornixTests": "Mornix",
        "MornixUITests": "Mornix",
    }
    dep_ids = {key: (oid(f"dep:{key}->{on}"), oid(f"proxy:{key}->{on}")) for key, on in DEPENDS_ON.items()}

    # Product references
    product_ids = {key: oid("product:" + key) for key, _, _, _ in TARGETS}
    for key, product_name, _, _ in TARGETS:
        ext = PRODUCT_FILE_TYPES[key]
        emit("PBXFileReference", product_ids[key],
             f"{ref(product_ids[key], product_name)} = {{isa = PBXFileReference; explicitFileType = {q(ext)}; "
             f"includeInIndex = 0; path = {q(product_name)}; sourceTree = BUILT_PRODUCTS_DIR; }};")

    # Source file references
    for path, fid in sorted(file_refs.items()):
        emit("PBXFileReference", fid,
             f"{ref(fid, os.path.basename(path))} = {{isa = PBXFileReference; lastKnownFileType = {file_type(path)}; "
             f"path = {q(os.path.basename(path))}; sourceTree = \"<group>\"; }};")

    # Build files
    for bid, comment, fid, _, attrs in build_files:
        settings = f" settings = {{ATTRIBUTES = ({', '.join(attrs)}, ); }};" if attrs else ""
        emit("PBXBuildFile", bid, f"{ref(bid, comment)} = {{isa = PBXBuildFile; fileRef = {ref(fid, comment.split(' in ')[0])};{settings} }};")

    # Swift package references, product dependencies and their build files
    seen_refs = []
    for ref_id, repo_url, _product, _prod_id in package_products:
        if ref_id in seen_refs:
            continue
        seen_refs.append(ref_id)
        minimum = next(m for url, m, _ in PACKAGE_REFERENCES if url == repo_url)
        emit("XCRemoteSwiftPackageReference", ref_id,
             f"{ref(ref_id, 'XCRemoteSwiftPackageReference')} = {{isa = XCRemoteSwiftPackageReference; "
             f"repositoryURL = {q(repo_url)}; requirement = {{kind = upToNextMajorVersion; "
             f"minimumVersion = {q(minimum)}; }}; }};")
    for ref_id, _repo_url, product, prod_id in package_products:
        emit("XCSwiftPackageProductDependency", prod_id,
             f"{ref(prod_id, product)} = {{isa = XCSwiftPackageProductDependency; "
             f"package = {ref(ref_id, 'XCRemoteSwiftPackageReference')}; productName = {product}; }};")
    for bid, comment, prod_id, product in package_builds:
        emit("PBXBuildFile", bid,
             f"{ref(bid, comment)} = {{isa = PBXBuildFile; productRef = {ref(prod_id, product)}; }};")

    # Groups
    children = {}
    for path, fid in sorted(file_refs.items()):
        children.setdefault(os.path.dirname(path), []).append(ref(fid, os.path.basename(path)))
    for d, gid in sorted(groups.items()):
        parent = os.path.dirname(d)
        children.setdefault(parent, []).append(ref(gid, os.path.basename(d)))
    for d, gid in sorted(groups.items()):
        lines = [f"{ref(gid, os.path.basename(d))} = {{",
                 "\t\t\tisa = PBXGroup;",
                 "\t\t\tchildren = (",
                 "".join(f"\t\t\t\t{c},\n" for c in children.get(d, [])),
                 "\t\t\t);",
                 f"\t\t\tname = {q(os.path.basename(d))};",
                 f"\t\t\tpath = {q(os.path.basename(d))};",
                 "\t\t\tsourceTree = \"<group>\";",
                 "\t\t};"]
        emit("PBXGroup", gid, "\n".join(lines))

    lines = [f"{ref(products_group, 'Products')} = {{",
             "\t\t\tisa = PBXGroup;",
             "\t\t\tchildren = (",
             "".join(f"\t\t\t\t{ref(product_ids[k], p)},\n" for k, p, _, _ in TARGETS),
             "\t\t\t);",
             "\t\t\tname = Products;",
             "\t\t\tsourceTree = \"<group>\";",
             "\t\t};"]
    emit("PBXGroup", products_group, "\n".join(lines))

    top_level = [groups[k] for k in ("Mornix", "MornixWidgets", "MornixTests", "MornixUITests")
                 if k in groups]
    for extra in ("docs", "scripts", BASE_CONFIG_DIR):
        if extra in groups:
            top_level.append(groups[extra])
    top_level.append(products_group)
    lines = [f"{ref(main_group, '<group>')} = {{",
             "\t\t\tisa = PBXGroup;",
             "\t\t\tchildren = (",
             "".join(f"\t\t\t\t{ref(g, k)},\n" for g, k in zip(top_level, names_for(top_level, groups, products_group))),
             "\t\t\t);",
             "\t\t\tsourceTree = \"<group>\";",
             "\t\t};"]
    emit("PBXGroup", main_group, "\n".join(lines))

    # Build phases
    for key, _, _, _ in TARGETS:
        for label in ("Sources", "Frameworks", "Resources"):
            pid = phase_ids[key][label]
            isa = {"Sources": "PBXSourcesBuildPhase", "Frameworks": "PBXFrameworksBuildPhase",
                   "Resources": "PBXResourcesBuildPhase"}[label]
            files = sources[key] if label == "Sources" else resources[key] if label == "Resources" else []
            if label == "Frameworks" and key == PACKAGE_TARGET:
                files = files + [(bid, comment) for bid, comment, _, _ in package_builds]
            lines = [f"{ref(pid, label)} = {{",
                     f"\t\t\tisa = {isa};",
                     "\t\t\tbuildActionMask = 2147483647;",
                     "\t\t\tfiles = (",
                     "".join(f"\t\t\t\t{ref(b, c)},\n" for b, c in files),
                     "\t\t\t);",
                     "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
                     "\t\t};"]
            emit(isa, pid, "\n".join(lines))

    lines = [f"{ref(embed_phase, 'Embed Foundation Extensions')} = {{",
             "\t\t\tisa = PBXCopyFilesBuildPhase;",
             "\t\t\tbuildActionMask = 2147483647;",
             "\t\t\tdstPath = \"\";",
             "\t\t\tdstSubfolderSpec = 13;",
             "\t\t\tfiles = (",
             f"\t\t\t\t{ref(embed_build, 'MornixWidgets.appex in Embed Foundation Extensions')},",
             "\t\t\t);",
             "\t\t\tname = \"Embed Foundation Extensions\";",
             "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
             "\t\t};"]
    emit("PBXCopyFilesBuildPhase", embed_phase, "\n".join(lines))

    # Target dependencies (see DEPENDS_ON)
    for key, on in DEPENDS_ON.items():
        dep_id, proxy_id = dep_ids[key]
        emit("PBXContainerItemProxy", proxy_id,
             "\n".join([
                 f"{ref(proxy_id, 'PBXContainerItemProxy')} = {{",
                 "\t\t\tisa = PBXContainerItemProxy;",
                 f"\t\t\tcontainerPortal = {ref(project_id, 'Project object')};",
                 "\t\t\tproxyType = 1;",
                 f"\t\t\tremoteGlobalIDString = {target_ids[on]};",
                 f"\t\t\tremoteInfo = {on};",
                 "\t\t};"]))
        emit("PBXTargetDependency", dep_id,
             "\n".join([
                 f"{ref(dep_id, 'PBXTargetDependency')} = {{",
                 "\t\t\tisa = PBXTargetDependency;",
                 f"\t\t\ttarget = {ref(target_ids[on], on)};",
                 f"\t\t\ttargetProxy = {ref(proxy_id, 'PBXContainerItemProxy')};",
                 "\t\t};"]))

    # Native targets
    for key, product_name, product_type, bundle_id in TARGETS:
        tid = target_ids[key]
        phases = [phase_ids[key]["Sources"], phase_ids[key]["Frameworks"], phase_ids[key]["Resources"]]
        phase_names = ["Sources", "Frameworks", "Resources"]
        if key == "Mornix":
            phases.append(embed_phase)
            phase_names.append("Embed Foundation Extensions")
        deps = [(dep_ids[key][0], "PBXTargetDependency")] if key in DEPENDS_ON else []
        # `packageProductDependencies` only on the target that links the
        # packages — Xcode does not write an empty list on the others.
        if key == PACKAGE_TARGET and package_products:
            package_block = ("\t\t\tpackageProductDependencies = (\n"
                             + "".join(f"\t\t\t\t{ref(prod_id, product)},\n"
                                       for _r, _u, product, prod_id in package_products)
                             + "\t\t\t);")
        else:
            package_block = ""
        lines = [f"{ref(tid, key)} = {{",
                 "\t\t\tisa = PBXNativeTarget;",
                 f"\t\t\tbuildConfigurationList = {ref(oid(f'cfglist:{key}'), f'Build configuration list for PBXNativeTarget \"{key}\"')};",
                 "\t\t\tbuildPhases = (",
                 "".join(f"\t\t\t\t{ref(p, n)},\n" for p, n in zip(phases, phase_names)),
                 "\t\t\t);",
                 "\t\t\tbuildRules = (",
                 "\t\t\t);",
                 "\t\t\tdependencies = (",
                 "".join(f"\t\t\t\t{ref(d, n)},\n" for d, n in deps),
                 "\t\t\t);",
                 f"\t\t\tname = {key};",
                 f"\t\t\tproductName = {key};",
                 package_block,
                 f"\t\t\tproductReference = {ref(product_ids[key], product_name)};",
                 f"\t\t\tproductType = \"{product_type}\";",
                 "\t\t};"]
        emit("PBXNativeTarget", tid, "\n".join(lines))

    # Configurations
    for cfg in ("Debug", "Release"):
        is_debug = cfg == "Debug"
        # ENABLE_ADS switch (brief §3.5). `MX_ADS` is 1 by default in BOTH
        # configurations, so the default build shows the ad placeholder.
        # Turn it off from the command line with `MX_ADS=0`.
        #
        # It is done through an indirection rather than by overriding
        # SWIFT_ACTIVE_COMPILATION_CONDITIONS itself: the override the brief
        # prescribes, `SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited)'`,
        # is a no-op here, because this project-level definition is already
        # the top of the inheritance chain and `$(inherited)` resolves to
        # nothing distinct (verified: swiftc still receives -DENABLE_ADS).
        settings = [
            ("ALWAYS_SEARCH_USER_PATHS", "NO"),
            ("CLANG_ENABLE_MODULES", "YES"),
            ("CLANG_ENABLE_OBJC_ARC", "YES"),
            ("COPY_PHASE_STRIP", "NO"),
            ("DEBUG_INFORMATION_FORMAT", "dwarf" if is_debug else "dwarf-with-dsym"),
            ("ENABLE_STRICT_OBJC_MSGSEND", "YES"),
            ("ENABLE_USER_SCRIPT_SANDBOXING", "YES"),
            ("ENABLE_TESTABILITY", "YES" if is_debug else "NO"),
            ("GCC_C_LANGUAGE_STANDARD", "gnu17"),
            ("GCC_NO_COMMON_BLOCKS", "YES"),
            ("GCC_OPTIMIZATION_LEVEL", "0" if is_debug else "s"),
            ("IPHONEOS_DEPLOYMENT_TARGET", DEPLOYMENT_TARGET),
            ("MTL_ENABLE_DEBUG_INFO", "INCLUDE_SOURCE" if is_debug else "NO"),
            ("MTL_FAST_MATH", "YES"),
            ("MX_ADS", "1"),
            ("MX_ADS_0", ""),
            ("MX_ADS_1", "ENABLE_ADS"),
            ("ONLY_ACTIVE_ARCH", "YES" if is_debug else "NO"),
            ("SDKROOT", "iphoneos"),
            # `$(MX_ADS_$(MX_ADS))` expands to ENABLE_ADS when MX_ADS=1 and
            # to nothing when MX_ADS=0.
            ("SWIFT_ACTIVE_COMPILATION_CONDITIONS",
             "DEBUG $(MX_ADS_$(MX_ADS))" if is_debug else "$(MX_ADS_$(MX_ADS))"),
            ("SWIFT_OPTIMIZATION_LEVEL", "-Onone" if is_debug else "-O"),
            ("SWIFT_VERSION", SWIFT_VERSION),
        ]
        cid = oid(f"cfg:project:{cfg}")
        # Base configuration: Debug.xcconfig for Debug, Release.xcconfig for
        # Release. Each is the one place its configuration can pick up a local,
        # never-committed include; the Debug one also carries the sandbox flag,
        # the Release one must carry the team id and nothing else.
        base_file = BASE_CONFIG_FILE if is_debug else RELEASE_CONFIG_FILE
        base = ("\t\t\tbaseConfigurationReference = "
                f"{ref(file_refs[base_file], os.path.basename(base_file))};\n")
        emit("XCBuildConfiguration", cid,
             f"{ref(cid, cfg)} = {{\n\t\t\tisa = XCBuildConfiguration;\n{base}\t\t\tbuildSettings = {{\n"
             f"{settings_block(settings)}\t\t\t}};\n\t\t\tname = {cfg};\n\t\t}};")

    for key, product_name, product_type, bundle_id in TARGETS:
        for cfg in ("Debug", "Release"):
            is_debug = cfg == "Debug"
            settings = [
                ("CODE_SIGN_STYLE", "Automatic"),
                ("CURRENT_PROJECT_VERSION", "1"),
                ("GENERATE_INFOPLIST_FILE", "YES"),
                ("MARKETING_VERSION", "1.0"),
                ("PRODUCT_BUNDLE_IDENTIFIER", bundle_id),
                ("PRODUCT_NAME", "$(TARGET_NAME)"),
                ("SDKROOT", "iphoneos"),
                ("SUPPORTED_PLATFORMS", "iphoneos iphonesimulator"),
                ("SUPPORTS_MACCATALYST", "NO"),
                ("SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD", "NO"),
                # NO on purpose: both catalogs are generator-owned. See the
                # header, "String extraction is off".
                ("SWIFT_EMIT_LOC_STRINGS", "NO"),
                ("SWIFT_VERSION", SWIFT_VERSION),
                ("TARGETED_DEVICE_FAMILY", "1"),
                ("IPHONEOS_DEPLOYMENT_TARGET", DEPLOYMENT_TARGET),
            ]
            if key in ("Mornix", "MornixWidgets"):
                settings.append(("LD_RUNPATH_SEARCH_PATHS", ["$(inherited)", "@executable_path/Frameworks"]))
            if key == "Mornix":
                settings += [
                    ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"),
                    # GENERATE_INFOPLIST_FILE stays YES; this file only adds
                    # NSAlarmKitUsageDescription, which the INFOPLIST_KEY_*
                    # generator does not emit (verified: the key is dropped).
                    ("INFOPLIST_FILE", "Mornix/Resources/Info.plist"),
                    ("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME", "AccentColor"),
                    ("ENABLE_PREVIEWS", "YES"),
                    ("INFOPLIST_KEY_CFBundleDisplayName", "Mornix"),
                    ("INFOPLIST_KEY_UIApplicationSceneManifest_Generation", "YES"),
                    ("INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents", "YES"),
                    ("INFOPLIST_KEY_UILaunchScreen_Generation", "YES"),
                    # M6: portrait everywhere except the ringing page, which
                    # also lays out in landscape. The app delegate narrows this
                    # to `.portrait` unless an alarm is alerting. The separator
                    # is a space: the build setting is a list, and the built
                    # product's Info.plist gets the array
                    # `UISupportedInterfaceOrientations~iphone`.
                    ("INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone", "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"),
                ]
            if key == "MornixWidgets":
                settings += [
                    ("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME", "AccentColor"),
                    # GENERATE_INFOPLIST_FILE stays YES; this file only adds the
                    # NSExtension dictionary, which INFOPLIST_KEY_* cannot express.
                    ("INFOPLIST_FILE", "MornixWidgets/Info.plist"),
                    # The same name as the app. Mornix/Resources/InfoPlist.xcstrings
                    # (shared with this target, see SHARED_WITH_WIDGET_FILES)
                    # supplies the zh-Hans / zh-Hant forms, so the extension is
                    # 简醒 / 簡醒 where the app is. That is a choice, not a
                    # platform rule: it avoids inventing a second user-visible
                    # name for what is the alarm's Live Activity (an
                    # ActivityConfiguration, M2), and no string in the app
                    # names the extension separately. What is a rule: with no
                    # display name at all, App Store Connect refuses the upload
                    # (2026-12-27, the first Archive of 1.0 (1)).
                    ("INFOPLIST_KEY_CFBundleDisplayName", "Mornix"),
                    ("SKIP_INSTALL", "YES"),
                    ("LD_RUNPATH_SEARCH_PATHS", ["$(inherited)", "@executable_path/Frameworks",
                                                  "@executable_path/../../Frameworks"]),
                ]
            if key == "MornixTests":
                settings += [
                    ("TEST_HOST", "$(BUILT_PRODUCTS_DIR)/Mornix.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Mornix"),
                    ("BUNDLE_LOADER", "$(TEST_HOST)"),
                ]
            if key == "MornixUITests":
                settings += [("TEST_TARGET_NAME", "Mornix")]
            cid = cfg_ids[(key, cfg)]
            emit("XCBuildConfiguration", cid,
                 f"{ref(cid, cfg)} = {{\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = {{\n"
                 f"{settings_block(settings)}\t\t\t}};\n\t\t\tname = {cfg};\n\t\t}};")
        lid = oid(f"cfglist:{key}")
        emit("XCConfigurationList", lid,
             f"{ref(lid, f'Build configuration list for PBXNativeTarget \"{key}\"')} = {{\n"
             "\t\t\tisa = XCConfigurationList;\n\t\t\tbuildConfigurations = (\n"
             + "".join(f"\t\t\t\t{ref(cfg_ids[(key, c)], c)},\n" for c in ("Debug", "Release"))
             + "\t\t\t);\n\t\t\tdefaultConfigurationIsVisible = 0;\n\t\t\tdefaultConfigurationName = Release;\n\t\t};")

    project_cfg_list = oid("cfglist:project")
    emit("XCConfigurationList", project_cfg_list,
         f"{ref(project_cfg_list, 'Build configuration list for PBXProject \"Mornix\"')} = {{\n"
         "\t\t\tisa = XCConfigurationList;\n\t\t\tbuildConfigurations = (\n"
         + "".join(f"\t\t\t\t{ref(oid(f'cfg:project:{c}'), c)},\n" for c in ("Debug", "Release"))
         + "\t\t\t);\n\t\t\tdefaultConfigurationIsVisible = 0;\n\t\t\tdefaultConfigurationName = Release;\n\t\t};")

    # Project object
    target_attrs = "".join(
        f"\t\t\t\t{target_ids[k]} = {{\n\t\t\t\t\tCreatedOnToolsVersion = 27.3;\n\t\t\t\t}};\n"
        for k, _, _, _ in TARGETS)
    # `packageReferences` only when there is a package at all.
    package_refs_block = ""
    if package_products:
        package_refs_block = ("\t\t\tpackageReferences = (\n"
                              + "".join(f"\t\t\t\t{ref(r, 'XCRemoteSwiftPackageReference')},\n"
                                        for r in dict.fromkeys(r for r, _, _, _ in package_products))
                              + "\t\t\t);")
    emit("PBXProject", project_id,
         "\n".join([
             f"{ref(project_id, 'Project object')} = {{",
             "\t\t\tisa = PBXProject;",
             "\t\t\tattributes = {",
             "\t\t\t\tBuildIndependentTargetsInParallel = 1;",
             "\t\t\t\tLastSwiftUpdateCheck = 2700;",
             "\t\t\t\tLastUpgradeCheck = 2700;",
             "\t\t\t\tTargetAttributes = {", target_attrs.rstrip("\n"), "\t\t\t\t};",
             "\t\t\t};",
             f"\t\t\tbuildConfigurationList = {ref(project_cfg_list, 'Build configuration list for PBXProject \"Mornix\"')};",
             "\t\t\tcompatibilityVersion = \"Xcode 14.0\";",
             "\t\t\tdevelopmentRegion = en;",
             "\t\t\thasScannedForEncodings = 0;",
             "\t\t\tknownRegions = (",
             "\t\t\t\ten,",
             "\t\t\t\tBase,",
             "\t\t\t\t\"zh-Hans\",",
             "\t\t\t\t\"zh-Hant\",",
             "\t\t\t);",
             f"\t\t\tmainGroup = {ref(main_group, '<group>')};",
             package_refs_block,
             f"\t\t\tproductRefGroup = {ref(products_group, 'Products')};",
             "\t\t\tprojectDirPath = \"\";",
             "\t\t\tprojectRoot = \"\";",
             "\t\t\ttargets = (",
             "".join(f"\t\t\t\t{ref(target_ids[k], k)},\n" for k, _, _, _ in TARGETS),
             "\t\t\t);",
             "\t\t};"]))

    # ---- write -----------------------------------------------------------
    order = ["PBXBuildFile", "PBXContainerItemProxy", "PBXCopyFilesBuildPhase", "PBXFileReference",
             "PBXFrameworksBuildPhase", "PBXGroup", "PBXNativeTarget", "PBXProject",
             "PBXResourcesBuildPhase", "PBXSourcesBuildPhase", "PBXTargetDependency",
             "XCBuildConfiguration", "XCConfigurationList", "XCRemoteSwiftPackageReference",
             "XCSwiftPackageProductDependency"]
    lines = ["// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {", "\t};",
             "\tobjectVersion = 56;", "\tobjects = {", ""]
    for section in order:
        items = [t for s, _, t in out if s == section]
        if not items:
            continue
        lines.append(f"/* Begin {section} section */")
        for t in items:
            lines.append("\t\t" + t)
        lines.append(f"/* End {section} section */")
        lines.append("")
    lines += ["\t};", f"\trootObject = {ref(project_id, 'Project object')};", "}", ""]
    os.makedirs(PROJECT_DIR, exist_ok=True)
    with open(PBXPROJ_PATH, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))

    n_files = len(file_refs) + len(TARGETS)
    print(f"wrote {os.path.relpath(PBXPROJ_PATH, REPO_ROOT)}: "
          f"{n_files} file refs, {len(build_files)} build files, {len(TARGETS)} targets")
    write_shared_scheme(target_ids)
    write_package_resolved()


def write_package_resolved():
    """Write `Package.resolved` from RESOLVED_PINS (see the header).

    Emitted from a table rather than copied from a resolution run: the
    generator has to work on a machine that cannot resolve packages (the
    nested sandbox `xcodebuild` needs is unavailable there), and the result
    has to be byte-identical from one run to the next.
    """
    if not RESOLVED_PINS:
        return
    import json
    pins = [{
        "identity": identity,
        "kind": "remoteSourceControl",
        "location": location,
        "state": {"revision": revision, "version": version},
    } for identity, location, revision, version in RESOLVED_PINS]
    document = {"pins": pins, "version": 2}
    os.makedirs(os.path.dirname(PACKAGE_RESOLVED_PATH), exist_ok=True)
    with open(PACKAGE_RESOLVED_PATH, "w", encoding="utf-8") as fh:
        json.dump(document, fh, indent=2)
        fh.write("\n")
    print(f"wrote {os.path.relpath(PACKAGE_RESOLVED_PATH, REPO_ROOT)}: {len(pins)} pins")


def write_shared_scheme(target_ids):
    """Shared scheme `Mornix`: build App + Widget, run MornixTests + MornixUITests.

    Generated here so the BlueprintIdentifiers always match the pbxproj.
    """
    def buildable(key, name):
        return ("            <BuildableReference\n"
                "               BuildableIdentifier = \"primary\"\n"
                f"               BlueprintIdentifier = \"{target_ids[key]}\"\n"
                f"               BuildableName = \"{name}\"\n"
                f"               BlueprintName = \"{key}\"\n"
                "               ReferencedContainer = \"container:Mornix.xcodeproj\">\n"
                "            </BuildableReference>\n")

    def build_entry(key, name):
        return ("         <BuildActionEntry\n"
                "            buildForTesting = \"YES\"\n"
                "            buildForRunning = \"YES\"\n"
                "            buildForProfiling = \"YES\"\n"
                "            buildForArchiving = \"YES\"\n"
                "            buildForAnalyzing = \"YES\">\n"
                + buildable(key, name) +
                "         </BuildActionEntry>\n")

    def testable(key, name):
        return ("         <TestableReference\n"
                "            skipped = \"NO\">\n"
                + buildable(key, name) +
                "         </TestableReference>\n")

    def runnable(key, name):
        return ("      <BuildableProductRunnable\n"
                "         runnableDebuggingMode = \"0\">\n"
                + buildable(key, name) +
                "      </BuildableProductRunnable>\n")

    app = ("Mornix", "Mornix.app")
    widget = ("MornixWidgets", "MornixWidgets.appex")
    unit = ("MornixTests", "MornixTests.xctest")
    ui = ("MornixUITests", "MornixUITests.xctest")

    xml = ("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
           "<Scheme\n"
           "   LastUpgradeVersion = \"2700\"\n"
           "   version = \"1.7\">\n"
           "   <BuildAction\n"
           "      parallelizeBuildables = \"YES\"\n"
           "      buildImplicitDependencies = \"YES\">\n"
           "      <BuildActionEntries>\n"
           + build_entry(*app) + build_entry(*widget) +
           "      </BuildActionEntries>\n"
           "   </BuildAction>\n"
           "   <TestAction\n"
           "      buildConfiguration = \"Debug\"\n"
           "      selectedDebuggerIdentifier = \"Xcode.DebuggerFoundation.Debugger.LLDB\"\n"
           "      selectedLauncherIdentifier = \"Xcode.DebuggerFoundation.Launcher.LLDB\"\n"
           "      shouldUseLaunchSchemeArgsEnv = \"YES\">\n"
           "      <Testables>\n"
           + testable(*unit) + testable(*ui) +
           "      </Testables>\n"
           "   </TestAction>\n"
           "   <LaunchAction\n"
           "      buildConfiguration = \"Debug\"\n"
           "      selectedDebuggerIdentifier = \"Xcode.DebuggerFoundation.Debugger.LLDB\"\n"
           "      selectedLauncherIdentifier = \"Xcode.DebuggerFoundation.Launcher.LLDB\"\n"
           "      launchStyle = \"0\"\n"
           "      useCustomWorkingDirectory = \"NO\"\n"
           "      ignoresPersistentStateOnLaunch = \"NO\"\n"
           "      debugDocumentVersioning = \"YES\"\n"
           "      debugServiceExtension = \"internal\"\n"
           "      allowLocationSimulation = \"YES\">\n"
           + runnable(*app) +
           "   </LaunchAction>\n"
           "   <ProfileAction\n"
           "      buildConfiguration = \"Release\"\n"
           "      shouldUseLaunchSchemeArgsEnv = \"YES\"\n"
           "      savedToolIdentifier = \"\"\n"
           "      useCustomWorkingDirectory = \"NO\"\n"
           "      debugDocumentVersioning = \"YES\">\n"
           + runnable(*app) +
           "   </ProfileAction>\n"
           "   <AnalyzeAction\n"
           "      buildConfiguration = \"Debug\">\n"
           "   </AnalyzeAction>\n"
           "   <ArchiveAction\n"
           "      buildConfiguration = \"Release\"\n"
           "      revealArchiveInOrganizer = \"YES\">\n"
           "   </ArchiveAction>\n"
           "</Scheme>\n")
    path = os.path.join(PROJECT_DIR, "xcshareddata", "xcschemes", "Mornix.xcscheme")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(xml)
    print(f"wrote {os.path.relpath(path, REPO_ROOT)}")


def q(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def names_for(ids, groups, products_group):
    names = []
    for i in ids:
        if i == products_group:
            names.append("Products")
        else:
            names.append(os.path.basename([d for d, g in groups.items() if g == i][0]))
    return names


if __name__ == "__main__":
    generate()

