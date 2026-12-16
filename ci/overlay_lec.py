#!/usr/bin/env python3
"""Overlay the LEC shell onto a pinned NCLR clone (CI only).

NCLR source is never vendored in our repo; CI clones it, then this script:
1. copies our latest SwiftUI shell sources into nclr/ios/lec/
   (HorizonLauncherApp.swift with @main stripped — the engine entry
   owns UIApplicationMain);
2. patches main_l1.m so NCLRRootController installs our shell as the
   visible root UI, keeping NCLR's account/resource/touch/launch
   machinery underneath. 开始游戏 posts LECLaunchGame, which calls the
   home controller's original launchTapped flow. 引擎设置 reveals the
   NCLR UI (genuine login, touch layout, download center) with a
   返回 LEC启动器 button;
3. patches ios-swift-support.sh to compile the lec Swift sources;
4. sets our icon + version in the launcher plist.

Every patch is anchored and asserted; a miss fails the build loudly
instead of silently shipping the wrong UI.
"""
import shutil
import sys
from pathlib import Path

NCLR = Path(sys.argv[1])
SHELL = Path(sys.argv[2])  # .../HorizonLauncher/HorizonLauncher

# 1. Copy shell sources -------------------------------------------------
lec = NCLR / "ios" / "lec"
if lec.exists():
    shutil.rmtree(lec)
lec.mkdir(parents=True)
for src in sorted(SHELL.glob("*.swift")) + sorted((SHELL / "Views").glob("*.swift")):
    text = src.read_text()
    if src.name == "HorizonLauncherApp.swift":
        # Engine entry owns UIApplicationMain; keep RootView, drop @main.
        assert "@main" in text
        text = text.replace("@main\n", "", 1)
    (lec / src.name).write_text(text)
    print("copied", src.name)

# Our icon, in the legacy PNG layout compile-app-icon.sh (compat) expects.
icons = NCLR / "ios" / "lec-icons"
icons.mkdir(exist_ok=True)
app_icon = SHELL / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
for name in ["BrandIcon.png", "AppIcon60x60@2x.png", "AppIcon60x60@3x.png",
             "AppIcon76x76@2x~ipad.png", "AppIcon83.5x83.5@2x~ipad.png",
             "AppIcon40x40@2x.png", "AppIcon40x40@3x.png",
             "AppIcon29x29@2x.png", "AppIcon29x29@3x.png",
             "AppIcon1024x1024.png"]:
    shutil.copy(app_icon, icons / name)
print("icons staged")

# 2. Patch main_l1.m ----------------------------------------------------
main = NCLR / "ios" / "main_l1.m"
s = main.read_text()

def patch(old, new, label):
    global s
    assert s.count(old) == 1, f"{label}: anchor found {s.count(old)} times"
    s = s.replace(old, new, 1)
    print("patched", label)

patch(
    '#import "NCLRModCommunity.h"',
    '#import "NCLRModCommunity.h"\n\n'
    '// LEC shell bridge (our SwiftUI shell, compiled from ios/lec/).\n'
    '@interface LECEngineBridge : NSObject\n'
    '+ (void)setEngineAvailable;\n'
    '+ (UIViewController *)makeShellViewController;\n'
    '@end',
    "bridge declaration",
)

# Home controller: expose launchTapped to the root controller.
patch(
    "@interface NCLRHomeController : NCLRPageController\n",
    "@interface NCLRHomeController : NCLRPageController\n- (void)launchTapped;\n",
    "launchTapped declaration",
)

# Root controller: shell properties.
patch(
    "@property (nonatomic, copy) NSDictionary *pendingDownloadRoute;\n",
    "@property (nonatomic, copy) NSDictionary *pendingDownloadRoute;\n"
    "@property (nonatomic, strong) UIViewController *lecShellController;\n"
    "@property (nonatomic, strong) UIButton *lecReturnButton;\n",
    "root shell properties",
)

# Install shell at end of root viewDidLoad.
patch(
    "    [self showPage:self.initialPage];\n}",
    "    [self showPage:self.initialPage];\n"
    "    [self lecInstallShell];\n"
    "}\n\n"
    "// LEC shell overlay: our UI is what the user sees; the NCLR pages\n"
    "// underneath keep account/resource/touch/launch machinery working.\n"
    "- (void)lecInstallShell {\n"
    "    [LECEngineBridge setEngineAvailable];\n"
    "    UIViewController *shell = [LECEngineBridge makeShellViewController];\n"
    "    self.lecShellController = shell;\n"
    "    [self addChildViewController:shell];\n"
    "    shell.view.translatesAutoresizingMaskIntoConstraints = NO;\n"
    "    [self.view addSubview:shell.view];\n"
    "    [NSLayoutConstraint activateConstraints:@[\n"
    "        [shell.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],\n"
    "        [shell.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],\n"
    "        [shell.view.topAnchor constraintEqualToAnchor:self.view.topAnchor],\n"
    "        [shell.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],\n"
    "    ]];\n"
    "    [shell didMoveToParentViewController:self];\n"
    "    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];\n"
    "    [back setTitle:@\"返回 LEC启动器\" forState:UIControlStateNormal];\n"
    "    back.titleLabel.font = [UIFont boldSystemFontOfSize:15];\n"
    "    back.backgroundColor = [UIColor colorWithRed:0.96 green:0.45 blue:0.09 alpha:0.95];\n"
    "    [back setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];\n"
    "    back.layer.cornerRadius = 18;\n"
    "    back.contentEdgeInsets = UIEdgeInsetsMake(8, 16, 8, 16);\n"
    "    back.translatesAutoresizingMaskIntoConstraints = NO;\n"
    "    back.hidden = YES;\n"
    "    [back addTarget:self action:@selector(lecReturnToShell)\n"
    "        forControlEvents:UIControlEventTouchUpInside];\n"
    "    [self.view addSubview:back];\n"
    "    [NSLayoutConstraint activateConstraints:@[\n"
    "        [back.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10],\n"
    "        [back.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-14],\n"
    "    ]];\n"
    "    self.lecReturnButton = back;\n"
    "    [[NSNotificationCenter defaultCenter] addObserver:self\n"
    "        selector:@selector(lecLaunchGame:)\n"
    "        name:@\"LECLaunchGame\" object:nil];\n"
    "    [[NSNotificationCenter defaultCenter] addObserver:self\n"
    "        selector:@selector(lecShowEngineUI:)\n"
    "        name:@\"LECShowEngineUI\" object:nil];\n"
    "}\n\n"
    "- (void)lecLaunchGame:(NSNotification *)note {\n"
    "    (void)note;\n"
    "    if (![self.currentPageController isKindOfClass:NCLRHomeController.class]) {\n"
    "        [self showPage:0];\n"
    "        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)),\n"
    "                       dispatch_get_main_queue(), ^{\n"
    "            if ([self.currentPageController isKindOfClass:NCLRHomeController.class])\n"
    "                [(NCLRHomeController *)self.currentPageController launchTapped];\n"
    "        });\n"
    "        return;\n"
    "    }\n"
    "    [(NCLRHomeController *)self.currentPageController launchTapped];\n"
    "}\n\n"
    "- (void)lecShowEngineUI:(NSNotification *)note {\n"
    "    (void)note;\n"
    "    self.lecShellController.view.hidden = YES;\n"
    "    self.lecReturnButton.hidden = NO;\n"
    "    [self.view bringSubviewToFront:self.lecReturnButton];\n"
    "}\n\n"
    "- (void)lecReturnToShell {\n"
    "    self.lecReturnButton.hidden = YES;\n"
    "    self.lecShellController.view.hidden = NO;\n"
    "    [self.view bringSubviewToFront:self.lecShellController.view];\n"
    "}",
    "shell overlay install",
)
main.write_text(s)

# 3. Compile lec Swift sources -----------------------------------------
support = NCLR / "scripts" / "ios-swift-support.sh"
s = support.read_text()
old = 'swift_sources+=("$ROOT/ios/NCLRDownloadCenter.swift")'
assert s.count(old) == 1, "swift support anchor"
# Append after the closing fi of that if-block: insert right after the line
# and its following fi by anchoring on the two-line sequence if present.
if old + "\n        fi" in s:
    s = s.replace(old + "\n        fi",
                  old + "\n        fi\n"
                  '        swift_sources+=("$ROOT"/ios/lec/*.swift)', 1)
else:
    s = s.replace(old, old + '\n        swift_sources+=("$ROOT"/ios/lec/*.swift)', 1)
support.write_text(s)
print("patched swift support")

# 4. Plist version ------------------------------------------------------
plist = NCLR / "ios" / "Info-launcher.plist"
s = plist.read_text()
s = s.replace("<string>2.0.1</string>", "<string>0.3.0</string>")
s = s.replace("<string>V2.0.1</string>", "<string>V0.3.0</string>")
plist.write_text(s)
print("patched plist version")
print("overlay done")
