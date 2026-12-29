#!/usr/bin/env python3
"""Generate a deterministic Wasl.xcodeproj from the files on disk."""

from __future__ import annotations

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJ = ROOT / "Wasl.xcodeproj"


def uid(name: str) -> str:
    return hashlib.sha1(name.encode()).hexdigest()[:24].upper()


def collect(folder: Path, suffixes: set[str]) -> list[Path]:
    files = [p for p in folder.rglob("*") if p.is_file() and p.suffix in suffixes]
    return sorted(files)


def main() -> None:
    app_sources = collect(ROOT / "Wasl", {".swift"})
    test_sources = collect(ROOT / "WaslTests", {".swift"})
    ui_sources = collect(ROOT / "WaslUITests", {".swift"})
    resources = [
        ROOT / "Wasl/Resources/Localizable.xcstrings",
        ROOT / "Wasl/Resources/PrivacyInfo.xcprivacy",
        ROOT / "Wasl/Resources/Wasl.storekit",
        ROOT / "Wasl/Resources/en.lproj/InfoPlist.strings",
        ROOT / "Wasl/Resources/ar.lproj/InfoPlist.strings",
        ROOT / "Wasl/Resources/Content/hafs-tanzil-uthmani-1.1.json",
        ROOT / "Wasl/Resources/Content/manifest.json",
        ROOT / "Wasl/Resources/Content/quran-uthmani.txt",
        ROOT / "Wasl/Resources/Content/TANZIL-NOTICE.txt",
        ROOT / "Wasl/Resources/Content/tanzil-quran-data.xml",
        ROOT / "Wasl/Resources/Assets.xcassets",
    ]

    objects: list[str] = []

    def add_file(path: Path, file_type: str) -> str:
        rel = path.relative_to(ROOT).as_posix()
        file_id = uid("file:" + rel)
        objects.append(
            f'\t\t{file_id} /* {path.name} */ = {{isa = PBXFileReference; lastKnownFileType = {file_type}; path = "{rel}"; sourceTree = SOURCE_ROOT; }};'
        )
        return file_id

    def file_type(path: Path) -> str:
        return {
            ".swift": "sourcecode.swift",
            ".plist": "text.plist.xml",
            ".xcstrings": "text.json.xcstrings",
            ".xcprivacy": "text.xml",
            ".storekit": "text.json",
            ".strings": "text.plist.strings",
            ".json": "text.json",
            ".txt": "text",
            ".xml": "text.xml",
            ".xcassets": "folder.assetcatalog",
        }[path.suffix]

    app_file_ids = [(path, add_file(path, file_type(path))) for path in app_sources]
    test_file_ids = [(path, add_file(path, "sourcecode.swift")) for path in test_sources]
    ui_file_ids = [(path, add_file(path, "sourcecode.swift")) for path in ui_sources]
    resource_ids = [(path, add_file(path, file_type(path))) for path in resources]
    info_id = add_file(ROOT / "Wasl/Resources/Info.plist", "text.plist.xml")

    def build_file(file_id: str, name: str) -> str:
        build_id = uid("build:" + file_id)
        objects.append(f"\t\t{build_id} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {name} */; }};")
        return build_id

    def resource_build(file_id: str, name: str) -> str:
        build_id = uid("res:" + file_id)
        objects.append(f"\t\t{build_id} /* {name} in Resources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {name} */; }};")
        return build_id

    app_builds = [build_file(fid, path.name) for path, fid in app_file_ids]
    test_builds = [build_file(fid, path.name) for path, fid in test_file_ids]
    ui_builds = [build_file(fid, path.name) for path, fid in ui_file_ids]
    res_builds = [resource_build(fid, path.name) for path, fid in resource_ids]

    package_id = uid("pkg:tilawa")
    product_id = uid("product:Tilawa")
    objects.append(
        f"""\t\t{package_id} /* XCRemoteSwiftPackageReference "tilawa" */ = {{
			isa = XCRemoteSwiftPackageReference;
			repositoryURL = "https://github.com/yazinsai/tilawa";
			requirement = {{
				kind = exactVersion;
				version = 3.0.0;
			}};
		}};"""
    )
    objects.append(
        f"""\t\t{product_id} /* Tilawa */ = {{
			isa = XCSwiftPackageProductDependency;
			package = {package_id} /* XCRemoteSwiftPackageReference "tilawa" */;
			productName = Tilawa;
		}};"""
    )
    tilawa_build = uid("build:tilawa")
    objects.append(f"\t\t{tilawa_build} /* Tilawa in Frameworks */ = {{isa = PBXBuildFile; productRef = {product_id} /* Tilawa */; }};")

    app_target = uid("target:Wasl")
    test_target = uid("target:WaslTests")
    ui_target = uid("target:WaslUITests")
    project_id = uid("project:Wasl")
    app_product = uid("product:Wasl.app")
    test_product = uid("product:WaslTests.xctest")
    ui_product = uid("product:WaslUITests.xctest")

    objects.append(f'\t\t{app_product} /* Wasl.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Wasl.app; sourceTree = BUILT_PRODUCTS_DIR; }};')
    objects.append(f'\t\t{test_product} /* WaslTests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = WaslTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};')
    objects.append(f'\t\t{ui_product} /* WaslUITests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = WaslUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};')

    def phase(kind: str, ident: str, files: list[str], extra: str = "") -> None:
        joined = "\n".join(f"\t\t\t\t{item}," for item in files)
        objects.append(
            f"""\t\t{ident} /* {kind} */ = {{
			isa = {kind};
			buildActionMask = 2147483647;
			files = (
{joined}
			);
			runOnlyForDeploymentPostprocessing = 0;{extra}
		}};"""
        )

    app_sources_phase = uid("phase:app-sources")
    app_frameworks_phase = uid("phase:app-frameworks")
    app_resources_phase = uid("phase:app-resources")
    test_sources_phase = uid("phase:test-sources")
    test_frameworks_phase = uid("phase:test-frameworks")
    ui_sources_phase = uid("phase:ui-sources")
    ui_frameworks_phase = uid("phase:ui-frameworks")
    phase("PBXSourcesBuildPhase", app_sources_phase, app_builds)
    phase("PBXFrameworksBuildPhase", app_frameworks_phase, [tilawa_build])
    phase("PBXResourcesBuildPhase", app_resources_phase, res_builds)
    phase("PBXSourcesBuildPhase", test_sources_phase, test_builds)
    phase("PBXFrameworksBuildPhase", test_frameworks_phase, [])
    phase("PBXSourcesBuildPhase", ui_sources_phase, ui_builds)
    phase("PBXFrameworksBuildPhase", ui_frameworks_phase, [])

    test_dep = uid("dep:tests")
    ui_dep = uid("dep:ui")
    test_proxy = uid("proxy:tests")
    ui_proxy = uid("proxy:ui")
    objects.append(f"\t\t{test_proxy} = {{isa = PBXContainerItemProxy; containerPortal = {project_id}; proxyType = 1; remoteGlobalIDString = {app_target}; remoteInfo = Wasl; }};")
    objects.append(f"\t\t{ui_proxy} = {{isa = PBXContainerItemProxy; containerPortal = {project_id}; proxyType = 1; remoteGlobalIDString = {app_target}; remoteInfo = Wasl; }};")
    objects.append(f"\t\t{test_dep} = {{isa = PBXTargetDependency; target = {app_target}; targetProxy = {test_proxy}; }};")
    objects.append(f"\t\t{ui_dep} = {{isa = PBXTargetDependency; target = {app_target}; targetProxy = {ui_proxy}; }};")

    objects.append(
        f"""\t\t{app_target} /* Wasl */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("cfglist:Wasl")};
			buildPhases = (
				{app_sources_phase},
				{app_frameworks_phase},
				{app_resources_phase},
			);
			buildRules = ();
			dependencies = ();
			name = Wasl;
			packageProductDependencies = (
				{product_id},
			);
			productName = Wasl;
			productReference = {app_product};
			productType = "com.apple.product-type.application";
		}};"""
    )
    objects.append(
        f"""\t\t{test_target} /* WaslTests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("cfglist:WaslTests")};
			buildPhases = (
				{test_sources_phase},
				{test_frameworks_phase},
			);
			buildRules = ();
			dependencies = (
				{test_dep},
			);
			name = WaslTests;
			productName = WaslTests;
			productReference = {test_product};
			productType = "com.apple.product-type.bundle.unit-test";
		}};"""
    )
    objects.append(
        f"""\t\t{ui_target} /* WaslUITests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {uid("cfglist:WaslUITests")};
			buildPhases = (
				{ui_sources_phase},
				{ui_frameworks_phase},
			);
			buildRules = ();
			dependencies = (
				{ui_dep},
			);
			name = WaslUITests;
			productName = WaslUITests;
			productReference = {ui_product};
			productType = "com.apple.product-type.bundle.ui-testing";
		}};"""
    )

    main_group = uid("group:main")
    products_group = uid("group:products")
    objects.append(
        f"""\t\t{products_group} = {{
			isa = PBXGroup;
			children = (
				{app_product},
				{test_product},
				{ui_product},
			);
			name = Products;
			sourceTree = "<group>";
		}};"""
    )
    children = [fid for _, fid in app_file_ids + test_file_ids + ui_file_ids + resource_ids] + [info_id, products_group]
    child_lines = "\n".join(f"\t\t\t\t{item}," for item in children)
    objects.append(
        f"""\t\t{main_group} = {{
			isa = PBXGroup;
			children = (
{child_lines}
			);
			sourceTree = "<group>";
		}};"""
    )

    def configs(name: str, debug_settings: str, release_settings: str) -> str:
        debug_id = uid(f"cfg:{name}:debug")
        release_id = uid(f"cfg:{name}:release")
        list_id = uid(f"cfglist:{name}")
        objects.append(f"\t\t{debug_id} = {{isa = XCBuildConfiguration; buildSettings = {{{debug_settings}\n\t\t\t}}; name = Debug; }};")
        objects.append(f"\t\t{release_id} = {{isa = XCBuildConfiguration; buildSettings = {{{release_settings}\n\t\t\t}}; name = Release; }};")
        objects.append(
            f"""\t\t{list_id} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{debug_id},
				{release_id},
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};"""
        )
        return list_id

    project_settings = """
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				SDKROOT = iphoneos;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
"""
    configs("project", project_settings + "\n\t\t\t\tENABLE_TESTABILITY = YES;\n\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";", project_settings)

    app_settings = f"""
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = Wasl/Resources/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = Wasl;
				LD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
				MARKETING_VERSION = 0.1.0;
				PRODUCT_BUNDLE_IDENTIFIER = app.wasl.revision;
				PRODUCT_NAME = Wasl;
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_STRICT_CONCURRENCY = targeted;
				TARGETED_DEVICE_FAMILY = "1,2";
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
"""
    configs("Wasl", app_settings, app_settings)
    test_settings = """
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				PRODUCT_BUNDLE_IDENTIFIER = app.wasl.revision.tests;
				PRODUCT_NAME = WaslTests;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/Wasl.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Wasl";
"""
    configs("WaslTests", test_settings, test_settings)
    ui_settings = """
				CODE_SIGN_STYLE = Automatic;
				GENERATE_INFOPLIST_FILE = YES;
				PRODUCT_BUNDLE_IDENTIFIER = app.wasl.revision.uitests;
				PRODUCT_NAME = WaslUITests;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_TARGET_NAME = Wasl;
"""
    configs("WaslUITests", ui_settings, ui_settings)

    objects.append(
        f"""\t\t{project_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
			}};
			buildConfigurationList = {uid("cfglist:project")};
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				ar,
				Base,
			);
			mainGroup = {main_group};
			packageReferences = (
				{package_id} /* XCRemoteSwiftPackageReference "tilawa" */,
			);
			productRefGroup = {products_group};
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{app_target},
				{test_target},
				{ui_target},
			);
		}};"""
    )

    body = "\n".join(objects)
    pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{
{body}
	}};
	rootObject = {project_id} /* Project object */;
}}
"""
    PROJ.mkdir(parents=True, exist_ok=True)
    (PROJ / "project.pbxproj").write_text(pbx, encoding="utf-8")

    scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app_target}" BuildableName = "Wasl.app" BlueprintName = "Wasl" ReferencedContainer = "container:Wasl.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference skipped = "NO">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{test_target}" BuildableName = "WaslTests.xctest" BlueprintName = "WaslTests" ReferencedContainer = "container:Wasl.xcodeproj"/>
         </TestableReference>
         <TestableReference skipped = "NO">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{ui_target}" BuildableName = "WaslUITests.xctest" BlueprintName = "WaslUITests" ReferencedContainer = "container:Wasl.xcodeproj"/>
         </TestableReference>
      </Testables>
      <StoreKitConfigurationFileReference identifier = "../../Wasl/Resources/Wasl.storekit"/>
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app_target}" BuildableName = "Wasl.app" BlueprintName = "Wasl" ReferencedContainer = "container:Wasl.xcodeproj"/>
      </BuildableProductRunnable>
      <StoreKitConfigurationFileReference identifier = "../../Wasl/Resources/Wasl.storekit"/>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app_target}" BuildableName = "Wasl.app" BlueprintName = "Wasl" ReferencedContainer = "container:Wasl.xcodeproj"/>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug"/>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES"/>
</Scheme>
"""
    scheme_dir = PROJ / "xcshareddata/xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    (scheme_dir / "Wasl.xcscheme").write_text(scheme, encoding="utf-8")
    print(f"Wrote project with {len(app_sources)} app sources")


if __name__ == "__main__":
    main()
