#!/usr/bin/env python3
"""Regenerate PinRange.xcodeproj (project.pbxproj + shared scheme) from the PinRange/ folder.

The committed project mirrors what XcodeGen produces from project.yml (same layout as
caloriecalc-ios-repo): objectVersion 56, iOS 16.0, Team LK6D22CWRJ, GoogleMobileAds SPM
package 13.13.0, bundle id com.hosungna.pinrange, MARKETING_VERSION 1.0.0 / build 1.

Run:  python3 tools/make_xcodeproj.py
"""
import hashlib
import os

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, "PinRange")
PROJ_DIR = os.path.join(REPO, "PinRange.xcodeproj")
BUNDLE_ID = "com.hosungna.pinrange"
PRODUCT = "PinRange"
TEAM = "LK6D22CWRJ"
MARKETING_VERSION = "1.0.0"
BUILD_NUMBER = "1"
DEPLOYMENT_TARGET = "16.0"
GMA_MIN_VERSION = "13.13.0"


def oid(name: str) -> str:
    return hashlib.md5(("pinrange:" + name).encode("utf-8")).hexdigest().upper()[:24]


# Deterministic object IDs
ID_PROJECT = oid("project")
ID_MAIN_GROUP = oid("group:main")
ID_SRC_GROUP = oid("group:src")
ID_PRODUCTS_GROUP = oid("group:products")
ID_PRODUCT_REF = oid("fileref:app")
ID_TARGET = oid("target")
ID_SOURCES_PHASE = oid("phase:sources")
ID_FRAMEWORKS_PHASE = oid("phase:frameworks")
ID_RESOURCES_PHASE = oid("phase:resources")
ID_PROJ_CFG_LIST = oid("cfglist:project")
ID_TARGET_CFG_LIST = oid("cfglist:target")
ID_PROJ_DEBUG = oid("cfg:project:debug")
ID_PROJ_RELEASE = oid("cfg:project:release")
ID_TARGET_DEBUG = oid("cfg:target:debug")
ID_TARGET_RELEASE = oid("cfg:target:release")
ID_PKG_REF = oid("pkg:GoogleMobileAds")
ID_PKG_PRODUCT = oid("pkgproduct:GoogleMobileAds")
ID_ASSETS_REF = oid("fileref:Assets.xcassets")
ID_ASSETS_BUILD = oid("buildfile:Assets.xcassets")
ID_INFOPLIST_REF = oid("fileref:Info.plist")
ID_GMA_BUILD = oid("buildfile:GoogleMobileAds")

swift_files = sorted(f for f in os.listdir(SRC) if f.endswith(".swift"))
assert len(swift_files) >= 8, swift_files

file_refs = {f: oid("fileref:" + f) for f in swift_files}
build_files = {f: oid("buildfile:" + f) for f in swift_files}

L = []
A = L.append

A("// !$*UTF8*$!")
A("{")
A("\tarchiveVersion = 1;")
A("\tclasses = {")
A("\t};")
A("\tobjectVersion = 56;")
A("\tobjects = {")
A("")

# ── PBXBuildFile ────────────────────────────────────────────────────────────
A("/* Begin PBXBuildFile section */")
for f in swift_files:
    A(f"\t\t{build_files[f]} /* {f} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_refs[f]} /* {f} */; }};")
A(f"\t\t{ID_ASSETS_BUILD} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {ID_ASSETS_REF} /* Assets.xcassets */; }};")
A(f"\t\t{ID_GMA_BUILD} /* GoogleMobileAds in Frameworks */ = {{isa = PBXBuildFile; productRef = {ID_PKG_PRODUCT} /* GoogleMobileAds */; }};")
A("/* End PBXBuildFile section */")
A("")

# ── PBXFileReference ────────────────────────────────────────────────────────
A("/* Begin PBXFileReference section */")
A(f"\t\t{ID_PRODUCT_REF} /* {PRODUCT}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {PRODUCT}.app; sourceTree = BUILT_PRODUCTS_DIR; }};")
A(f"\t\t{ID_ASSETS_REF} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = \"<group>\"; }};")
A(f"\t\t{ID_INFOPLIST_REF} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = \"<group>\"; }};")
for f in swift_files:
    A(f"\t\t{file_refs[f]} /* {f} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {f}; sourceTree = \"<group>\"; }};")
A("/* End PBXFileReference section */")
A("")

# ── PBXFrameworksBuildPhase ─────────────────────────────────────────────────
A("/* Begin PBXFrameworksBuildPhase section */")
A(f"\t\t{ID_FRAMEWORKS_PHASE} /* Frameworks */ = {{")
A("\t\t\tisa = PBXFrameworksBuildPhase;")
A("\t\t\tbuildActionMask = 2147483647;")
A("\t\t\tfiles = (")
A(f"\t\t\t\t{ID_GMA_BUILD} /* GoogleMobileAds in Frameworks */,")
A("\t\t\t);")
A("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
A("\t\t};")
A("/* End PBXFrameworksBuildPhase section */")
A("")

# ── PBXGroup ────────────────────────────────────────────────────────────────
A("/* Begin PBXGroup section */")
A(f"\t\t{ID_MAIN_GROUP} = {{")
A("\t\t\tisa = PBXGroup;")
A("\t\t\tchildren = (")
A(f"\t\t\t\t{ID_SRC_GROUP} /* {PRODUCT} */,")
A(f"\t\t\t\t{ID_PRODUCTS_GROUP} /* Products */,")
A("\t\t\t);")
A("\t\t\tsourceTree = \"<group>\";")
A("\t\t};")
A(f"\t\t{ID_PRODUCTS_GROUP} /* Products */ = {{")
A("\t\t\tisa = PBXGroup;")
A("\t\t\tchildren = (")
A(f"\t\t\t\t{ID_PRODUCT_REF} /* {PRODUCT}.app */,")
A("\t\t\t);")
A("\t\t\tname = Products;")
A("\t\t\tsourceTree = \"<group>\";")
A("\t\t};")
A(f"\t\t{ID_SRC_GROUP} /* {PRODUCT} */ = {{")
A("\t\t\tisa = PBXGroup;")
A("\t\t\tchildren = (")
for f in swift_files:
    A(f"\t\t\t\t{file_refs[f]} /* {f} */,")
A(f"\t\t\t\t{ID_ASSETS_REF} /* Assets.xcassets */,")
A(f"\t\t\t\t{ID_INFOPLIST_REF} /* Info.plist */,")
A("\t\t\t);")
A(f"\t\t\tpath = {PRODUCT};")
A("\t\t\tsourceTree = \"<group>\";")
A("\t\t};")
A("/* End PBXGroup section */")
A("")

# ── PBXNativeTarget ─────────────────────────────────────────────────────────
A("/* Begin PBXNativeTarget section */")
A(f"\t\t{ID_TARGET} /* {PRODUCT} */ = {{")
A("\t\t\tisa = PBXNativeTarget;")
A(f"\t\t\tbuildConfigurationList = {ID_TARGET_CFG_LIST} /* Build configuration list for PBXNativeTarget \"{PRODUCT}\" */;")
A("\t\t\tbuildPhases = (")
A(f"\t\t\t\t{ID_SOURCES_PHASE} /* Sources */,")
A(f"\t\t\t\t{ID_FRAMEWORKS_PHASE} /* Frameworks */,")
A(f"\t\t\t\t{ID_RESOURCES_PHASE} /* Resources */,")
A("\t\t\t);")
A("\t\t\tbuildRules = (")
A("\t\t\t);")
A("\t\t\tdependencies = (")
A("\t\t\t);")
A(f"\t\t\tname = {PRODUCT};")
A("\t\t\tpackageProductDependencies = (")
A(f"\t\t\t\t{ID_PKG_PRODUCT} /* GoogleMobileAds */,")
A("\t\t\t);")
A(f"\t\t\tproductName = {PRODUCT};")
A(f"\t\t\tproductReference = {ID_PRODUCT_REF} /* {PRODUCT}.app */;")
A("\t\t\tproductType = \"com.apple.product-type.application\";")
A("\t\t};")
A("/* End PBXNativeTarget section */")
A("")

# ── PBXProject ──────────────────────────────────────────────────────────────
A("/* Begin PBXProject section */")
A(f"\t\t{ID_PROJECT} /* Project object */ = {{")
A("\t\t\tisa = PBXProject;")
A("\t\t\tattributes = {")
A("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
A("\t\t\t\tLastSwiftUpdateCheck = 1500;")
A("\t\t\t\tLastUpgradeCheck = 1500;")
A("\t\t\t\tTargetAttributes = {")
A(f"\t\t\t\t\t{ID_TARGET} = {{")
A("\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;")
A("\t\t\t\t\t\tProvisioningStyle = Automatic;")
A("\t\t\t\t\t};")
A("\t\t\t\t};")
A("\t\t\t};")
A(f"\t\t\tbuildConfigurationList = {ID_PROJ_CFG_LIST} /* Build configuration list for PBXProject \"{PRODUCT}\" */;")
A("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
A("\t\t\tdevelopmentRegion = en;")
A("\t\t\thasScannedForEncodings = 0;")
A("\t\t\tknownRegions = (")
A("\t\t\t\ten,")
A("\t\t\t\tBase,")
A("\t\t\t);")
A(f"\t\t\tmainGroup = {ID_MAIN_GROUP};")
A("\t\t\tpackageReferences = (")
A(f"\t\t\t\t{ID_PKG_REF} /* XCRemoteSwiftPackageReference \"swift-package-manager-google-mobile-ads\" */,")
A("\t\t\t);")
A(f"\t\t\tproductRefGroup = {ID_PRODUCTS_GROUP} /* Products */;")
A("\t\t\tprojectDirPath = \"\";")
A("\t\t\tprojectRoot = \"\";")
A("\t\t\ttargets = (")
A(f"\t\t\t\t{ID_TARGET} /* {PRODUCT} */,")
A("\t\t\t);")
A("\t\t};")
A("/* End PBXProject section */")
A("")

# ── PBXResourcesBuildPhase ──────────────────────────────────────────────────
A("/* Begin PBXResourcesBuildPhase section */")
A(f"\t\t{ID_RESOURCES_PHASE} /* Resources */ = {{")
A("\t\t\tisa = PBXResourcesBuildPhase;")
A("\t\t\tbuildActionMask = 2147483647;")
A("\t\t\tfiles = (")
A(f"\t\t\t\t{ID_ASSETS_BUILD} /* Assets.xcassets in Resources */,")
A("\t\t\t);")
A("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
A("\t\t};")
A("/* End PBXResourcesBuildPhase section */")
A("")

# ── PBXSourcesBuildPhase ────────────────────────────────────────────────────
A("/* Begin PBXSourcesBuildPhase section */")
A(f"\t\t{ID_SOURCES_PHASE} /* Sources */ = {{")
A("\t\t\tisa = PBXSourcesBuildPhase;")
A("\t\t\tbuildActionMask = 2147483647;")
A("\t\t\tfiles = (")
for f in swift_files:
    A(f"\t\t\t\t{build_files[f]} /* {f} in Sources */,")
A("\t\t\t);")
A("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
A("\t\t};")
A("/* End PBXSourcesBuildPhase section */")
A("")

# ── XCBuildConfiguration ────────────────────────────────────────────────────
PROJECT_COMMON = [
    "ALWAYS_SEARCH_USER_PATHS = NO;",
    "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = YES;",
    "CLANG_ANALYZER_NONNULL = YES;",
    "CLANG_ANALYZER_NUMBER_OBJECT_CONVERSION = YES_AGGRESSIVE;",
    "CLANG_CXX_LANGUAGE_STANDARD = \"gnu++20\";",
    "CLANG_ENABLE_MODULES = YES;",
    "CLANG_ENABLE_OBJC_ARC = YES;",
    "CLANG_ENABLE_OBJC_WEAK = YES;",
    "CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING = YES;",
    "CLANG_WARN_BOOL_CONVERSION = YES;",
    "CLANG_WARN_COMMA = YES;",
    "CLANG_WARN_CONSTANT_CONVERSION = YES;",
    "CLANG_WARN_DEPRECATED_OBJC_IMPLEMENTATIONS = YES;",
    "CLANG_WARN_DIRECT_OBJC_ISA_USAGE = YES_ERROR;",
    "CLANG_WARN_DOCUMENTATION_COMMENTS = YES;",
    "CLANG_WARN_EMPTY_BODY = YES;",
    "CLANG_WARN_ENUM_CONVERSION = YES;",
    "CLANG_WARN_INFINITE_RECURSION = YES;",
    "CLANG_WARN_INT_CONVERSION = YES;",
    "CLANG_WARN_NON_LITERAL_NULL_CONVERSION = YES;",
    "CLANG_WARN_OBJC_IMPLICIT_RETAIN_SELF = YES;",
    "CLANG_WARN_OBJC_LITERAL_CONVERSION = YES;",
    "CLANG_WARN_OBJC_ROOT_CLASS = YES_ERROR;",
    "CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER = YES;",
    "CLANG_WARN_RANGE_LOOP_ANALYSIS = YES;",
    "CLANG_WARN_STRICT_PROTOTYPES = YES;",
    "CLANG_WARN_SUSPICIOUS_MOVE = YES;",
    "CLANG_WARN_UNGUARDED_AVAILABILITY = YES_AGGRESSIVE;",
    "CLANG_WARN_UNREACHABLE_CODE = YES;",
    "CLANG_WARN__DUPLICATE_METHOD_MATCH = YES;",
    "COPY_PHASE_STRIP = NO;",
    f"DEVELOPMENT_TEAM = {TEAM};",
    "ENABLE_STRICT_OBJC_MSGSEND = YES;",
    "ENABLE_USER_SCRIPT_SANDBOXING = YES;",
    "GCC_C_LANGUAGE_STANDARD = gnu17;",
    "GCC_NO_COMMON_BLOCKS = YES;",
    "GCC_WARN_64_TO_32_BIT_CONVERSION = YES;",
    "GCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;",
    "GCC_WARN_UNDECLARED_SELECTOR = YES;",
    "GCC_WARN_UNINITIALIZED_AUTOS = YES_AGGRESSIVE;",
    "GCC_WARN_UNUSED_FUNCTION = YES;",
    "GCC_WARN_UNUSED_VARIABLE = YES;",
    f"IPHONEOS_DEPLOYMENT_TARGET = {DEPLOYMENT_TARGET};",
    "LOCALIZATION_PREFERS_STRING_CATALOGS = YES;",
    "MTL_FAST_MATH = YES;",
    "SDKROOT = iphoneos;",
    "SWIFT_VERSION = 5.0;",
]
PROJECT_DEBUG_EXTRA = [
    "DEBUG_INFORMATION_FORMAT = dwarf;",
    "ENABLE_TESTABILITY = YES;",
    "GCC_DYNAMIC_NO_PIC = NO;",
    "GCC_OPTIMIZATION_LEVEL = 0;",
    "GCC_PREPROCESSOR_DEFINITIONS = (",
    "\t\"DEBUG=1\",",
    "\t\"$(inherited)\",",
    ");",
    "ONLY_ACTIVE_ARCH = YES;",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS = \"DEBUG $(inherited)\";",
    "SWIFT_OPTIMIZATION_LEVEL = \"-Onone\";",
]
PROJECT_RELEASE_EXTRA = [
    "DEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";",
    "ENABLE_NS_ASSERTIONS = NO;",
    "GCC_OPTIMIZATION_LEVEL = s;",
    "SWIFT_COMPILATION_MODE = wholemodule;",
    "SWIFT_OPTIMIZATION_LEVEL = \"-O\";",
    "VALIDATE_PRODUCT = YES;",
]
TARGET_COMMON = [
    "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
    "CODE_SIGN_STYLE = Automatic;",
    f"CURRENT_PROJECT_VERSION = {BUILD_NUMBER};",
    f"DEVELOPMENT_TEAM = {TEAM};",
    "GENERATE_INFOPLIST_FILE = NO;",
    f"INFOPLIST_FILE = {PRODUCT}/Info.plist;",
    f"IPHONEOS_DEPLOYMENT_TARGET = {DEPLOYMENT_TARGET};",
    "LD_RUNPATH_SEARCH_PATHS = (",
    "\t\"$(inherited)\",",
    "\t\"@executable_path/Frameworks\",",
    ");",
    f"MARKETING_VERSION = {MARKETING_VERSION};",
    f"PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE_ID};",
    f"PRODUCT_NAME = {PRODUCT};",
    "SUPPORTS_MACCATALYST = NO;",
    "SWIFT_EMIT_LOC_STRINGS = YES;",
    "SWIFT_VERSION = 5.0;",
    "TARGETED_DEVICE_FAMILY = 1;",
]


def emit_cfg(cid, name, lines, indent="\t\t"):
    A(f"{indent}{cid} /* {name} */ = {{")
    A(f"{indent}\tisa = XCBuildConfiguration;")
    A(f"{indent}\tbuildSettings = {{")
    for ln in lines:
        A(f"{indent}\t\t{ln}")
    A(f"{indent}\t}};")
    A(f"{indent}\tname = {name};")
    A(f"{indent}}};")


A("/* Begin XCBuildConfiguration section */")
emit_cfg(ID_PROJ_DEBUG, "Debug", PROJECT_COMMON + PROJECT_DEBUG_EXTRA)
emit_cfg(ID_PROJ_RELEASE, "Release", PROJECT_COMMON + PROJECT_RELEASE_EXTRA)
emit_cfg(ID_TARGET_DEBUG, "Debug", TARGET_COMMON)
emit_cfg(ID_TARGET_RELEASE, "Release", TARGET_COMMON)
A("/* End XCBuildConfiguration section */")
A("")

# ── XCConfigurationList ─────────────────────────────────────────────────────
A("/* Begin XCConfigurationList section */")
A(f"\t\t{ID_PROJ_CFG_LIST} /* Build configuration list for PBXProject \"{PRODUCT}\" */ = {{")
A("\t\t\tisa = XCConfigurationList;")
A("\t\t\tbuildConfigurations = (")
A(f"\t\t\t\t{ID_PROJ_DEBUG} /* Debug */,")
A(f"\t\t\t\t{ID_PROJ_RELEASE} /* Release */,")
A("\t\t\t);")
A("\t\t\tdefaultConfigurationIsVisible = 0;")
A("\t\t\tdefaultConfigurationName = Release;")
A("\t\t};")
A(f"\t\t{ID_TARGET_CFG_LIST} /* Build configuration list for PBXNativeTarget \"{PRODUCT}\" */ = {{")
A("\t\t\tisa = XCConfigurationList;")
A("\t\t\tbuildConfigurations = (")
A(f"\t\t\t\t{ID_TARGET_DEBUG} /* Debug */,")
A(f"\t\t\t\t{ID_TARGET_RELEASE} /* Release */,")
A("\t\t\t);")
A("\t\t\tdefaultConfigurationIsVisible = 0;")
A("\t\t\tdefaultConfigurationName = Release;")
A("\t\t};")
A("/* End XCConfigurationList section */")
A("")

# ── Swift packages ──────────────────────────────────────────────────────────
A("/* Begin XCRemoteSwiftPackageReference section */")
A(f"\t\t{ID_PKG_REF} /* XCRemoteSwiftPackageReference \"swift-package-manager-google-mobile-ads\" */ = {{")
A("\t\t\tisa = XCRemoteSwiftPackageReference;")
A("\t\t\trepositoryURL = \"https://github.com/googleads/swift-package-manager-google-mobile-ads.git\";")
A("\t\t\trequirement = {")
A("\t\t\t\tkind = upToNextMajorVersion;")
A(f"\t\t\t\tminimumVersion = {GMA_MIN_VERSION};")
A("\t\t\t};")
A("\t\t};")
A("/* End XCRemoteSwiftPackageReference section */")
A("")
A("/* Begin XCSwiftPackageProductDependency section */")
A(f"\t\t{ID_PKG_PRODUCT} /* GoogleMobileAds */ = {{")
A("\t\t\tisa = XCSwiftPackageProductDependency;")
A(f"\t\t\tpackage = {ID_PKG_REF} /* XCRemoteSwiftPackageReference \"swift-package-manager-google-mobile-ads\" */;")
A("\t\t\tproductName = GoogleMobileAds;")
A("\t\t};")
A("/* End XCSwiftPackageProductDependency section */")
A("")
A("\t};")
A(f"\trootObject = {ID_PROJECT} /* Project object */;")
A("}")

os.makedirs(os.path.join(PROJ_DIR, "xcshareddata", "xcschemes"), exist_ok=True)
with open(os.path.join(PROJ_DIR, "project.pbxproj"), "w", encoding="utf-8") as f:
    f.write("\n".join(L) + "\n")

scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1500"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ID_TARGET}"
               BuildableName = "{PRODUCT}.app"
               BlueprintName = "{PRODUCT}"
               ReferencedContainer = "container:{PRODUCT}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ID_TARGET}"
               BuildableName = "{PRODUCT}.app"
               BlueprintName = "{PRODUCT}"
               ReferencedContainer = "container:{PRODUCT}.xcodeproj">
            </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ID_TARGET}"
               BuildableName = "{PRODUCT}.app"
               BlueprintName = "{PRODUCT}"
               ReferencedContainer = "container:{PRODUCT}.xcodeproj">
            </BuildableReference>
         </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
with open(os.path.join(PROJ_DIR, "xcshareddata", "xcschemes", f"{PRODUCT}.xcscheme"), "w", encoding="utf-8") as f:
    f.write(scheme)

print(f"Wrote PinRange.xcodeproj: {len(swift_files)} Swift files -> {', '.join(swift_files)}")
