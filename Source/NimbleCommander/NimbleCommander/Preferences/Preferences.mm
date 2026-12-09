// Copyright (C) 2016-2025 Michael Kazakov. Subject to GNU General Public License version 3.
#include <NimbleCommander/Bootstrap/AppDelegate.h>
#include "PreferencesWindowGeneralTab.h"
#include "PreferencesWindowPanelsTab.h"
#include "PreferencesWindowViewerTab.h"
#include "PreferencesWindowExternalEditorsTab.h"
#include "PreferencesWindowTerminalTab.h"
#include "PreferencesWindowCompressionTab.h"
#include "PreferencesWindowHotkeysTab.h"
#include "PreferencesWindowToolsTab.h"
#include "PreferencesWindowThemesTab.h"
#include "PreferencesWindowLanguageTab.h"
#include "Preferences.h"
#include <NimbleCommander/Core/LaunchServices.h>
#include <NimbleCommanderCommon-Swift.h>
#include <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

// 2.1.21: sidebar settings tab. Implemented here instead of a new file so the Xcode
// project needs no surgery - the whole view is built in code, no nib involved.
// 2.1.22: the protocol conformance is not cosmetic. PreferencesWindowController
// bridges the ObjC array into a Swift array of existentials; an element that does
// not conform leaves a bogus slot, and the toolbar setup loop then traps on it.
@interface PreferencesWindowSidebarTab : NSViewController <PreferencesViewControllerProtocol>
@end

@implementation PreferencesWindowSidebarTab

- (NSString *)identifier
{
    return @"sidebar";
}

- (NSImage *)toolbarItemImage
{
    NSImage *const symbol = [NSImage imageWithSystemSymbolName:@"sidebar.left" accessibilityDescription:@"Sidebar"];
    if( symbol )
        return symbol;
    // Must never return nil - on the Swift side this is typed as a non-optional.
    NSImage *const fallback = [NSImage imageNamed:NSImageNamePreferencesGeneral];
    return fallback ?: [[NSImage alloc] init];
}

- (NSString *)toolbarItemLabel
{
    return @"侧栏";
}

- (void)loadView
{
    // 2.1.23: the root view size IS the window size - PreferencesWindowController
    // resizes the window to controller.view.bounds on every tab switch. Every other
    // tab uses 730pt wide, so a smaller view here makes the window jump when this
    // tab is selected.
    NSView *const root = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 730, 420)];

    NSTextField *const recent_label = [NSTextField labelWithString:@"「最近」最多显示"];
    NSTextField *const link_label = [NSTextField labelWithString:@"目录树联动"];

    NSPopUpButton *const recent_popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    for( int i = 1; i <= 20; ++i )
        [recent_popup addItemWithTitle:[NSString stringWithFormat:@"%d 个", i]];
    recent_popup.target = self;
    recent_popup.action = @selector(onRecentLimitChanged:);

    NSPopUpButton *const link_popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [link_popup addItemWithTitle:@"树 → 面板（默认）"];
    [link_popup addItemWithTitle:@"双向（树 ↔ 面板）"];
    [link_popup addItemWithTitle:@"不联动"];
    link_popup.target = self;
    link_popup.action = @selector(onLinkModeChanged:);

    NSUserDefaults *const defaults = NSUserDefaults.standardUserDefaults;
    const NSInteger stored_limit =
        [defaults objectForKey:@"nc.sidebar.recentLimit"] ? [defaults integerForKey:@"nc.sidebar.recentLimit"] : 5;
    const NSInteger limit = stored_limit < 1 ? 1 : (stored_limit > 20 ? 20 : stored_limit);
    [recent_popup selectItemAtIndex:limit - 1];
    const NSInteger stored_mode =
        [defaults objectForKey:@"nc.sidebar.linkMode"] ? [defaults integerForKey:@"nc.sidebar.linkMode"] : 0;
    [link_popup selectItemAtIndex:( stored_mode >= 0 && stored_mode <= 2 ) ? stored_mode : 0];

    NSGridView *const grid = [NSGridView gridViewWithViews:@[ @[ recent_label, recent_popup ],
                                                              @[ link_label, link_popup ] ]];
    grid.translatesAutoresizingMaskIntoConstraints = NO;
    grid.rowSpacing = 12;
    grid.columnSpacing = 12;
    [grid columnAtIndex:0].xPlacement = NSGridCellPlacementTrailing;
    [root addSubview:grid];
    [NSLayoutConstraint activateConstraints:@[
        [grid.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:20],
        [grid.topAnchor constraintEqualToAnchor:root.topAnchor constant:20],
    ]];
    self.view = root;
}

- (void)onRecentLimitChanged:(NSPopUpButton *)sender
{
    [NSUserDefaults.standardUserDefaults setInteger:sender.indexOfSelectedItem + 1
                                            forKey:@"nc.sidebar.recentLimit"];
}

- (void)onLinkModeChanged:(NSPopUpButton *)sender
{
    [NSUserDefaults.standardUserDefaults setInteger:sender.indexOfSelectedItem
                                            forKey:@"nc.sidebar.linkMode"];
}

@end

// 2.1.45: "系统集成" settings tab - the "take over folder opening" switch, same
// idea as ZFM's, built in code so the Xcode project needs no new files.
@interface PreferencesWindowIntegrationTab : NSViewController <PreferencesViewControllerProtocol>
@end

@implementation PreferencesWindowIntegrationTab {
    NSButton *m_FolderToggle;
    NSString *m_CommandToCopy;
}

- (void)viewWillAppear
{
    [super viewWillAppear];
    // Every time the pane is shown, mirror the *real* Launch Services state (the
    // window may have been closed since the last toggle) and make sure the checkbox
    // is clickable. Note: -[NSViewController loadViewIfNeeded] is macOS 14+, and this
    // project still targets 13.0 - touching -view loads it just as well, and when the
    // view is not loaded yet -loadView has already set the right state.
    (void)self.view;
    m_FolderToggle.enabled = YES;
    m_FolderToggle.state = nc::core::FolderHandler::IsEnabled() ? NSControlStateValueOn : NSControlStateValueOff;
}

- (NSString *)identifier
{
    return @"integration";
}

- (NSImage *)toolbarItemImage
{
    NSImage *const symbol = [NSImage imageWithSystemSymbolName:@"gearshape.2"
                                      accessibilityDescription:@"System integration"];
    if( symbol )
        return symbol;
    NSImage *const fallback = [NSImage imageNamed:NSImageNamePreferencesGeneral];
    return fallback ?: [[NSImage alloc] init];
}

- (NSString *)toolbarItemLabel
{
    return @"系统集成";
}

- (void)loadView
{
    NSView *const root = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 730, 420)];

    NSTextField *const section = [NSTextField labelWithString:@"系统集成"];
    section.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];

    NSButton *const toggle = [NSButton checkboxWithTitle:@"接管访达打开"
                                                  target:self
                                                  action:@selector(onToggleFolderHandler:)];
    toggle.state = nc::core::FolderHandler::IsEnabled() ? NSControlStateValueOn : NSControlStateValueOff;
    toggle.enabled = YES;
    m_FolderToggle = toggle;

    NSTextField *const hint = [NSTextField wrappingLabelWithString:
        @"其他应用的「打开文件夹」会直接用 Nimble Commander-wl 打开（访达的「在访达中显示」仍交给访达）。"
         "关闭后恢复为原来的默认程序，通常是访达。"];
    hint.font = [NSFont systemFontOfSize:11];
    hint.textColor = NSColor.secondaryLabelColor;

    for( NSView *v in @[ section, toggle, hint ] )
        v.translatesAutoresizingMaskIntoConstraints = NO;

    [root addSubview:section];
    [root addSubview:toggle];
    [root addSubview:hint];

    [NSLayoutConstraint activateConstraints:@[
        [section.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:20],
        [section.topAnchor constraintEqualToAnchor:root.topAnchor constant:20],
        [toggle.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:20],
        [toggle.topAnchor constraintEqualToAnchor:section.bottomAnchor constant:14],
        [hint.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:20],
        [hint.topAnchor constraintEqualToAnchor:toggle.bottomAnchor constant:8],
        [hint.widthAnchor constraintEqualToConstant:460],
    ]];

    self.view = root;
}

- (void)onToggleFolderHandler:(NSButton *)sender
{
    const bool turn_on = sender.state == NSControlStateValueOn;

    UTType *const type = [UTType typeWithIdentifier:@"public.folder"];
    if( type == nil ) {
        sender.state = turn_on ? NSControlStateValueOff : NSControlStateValueOn;
        [self showFolderHandlerFailure:@"系统没有提供文件夹的内容类型（public.folder）。"];
        return;
    }

    NSString *const target_id = turn_on ? NSBundle.mainBundle.bundleIdentifier : [self previousHandlerBundleID];
    NSURL *const app_url = turn_on ? NSBundle.mainBundle.bundleURL
                                   : [[NSWorkspace sharedWorkspace] URLForApplicationWithBundleIdentifier:target_id];
    if( target_id.length == 0 || app_url == nil ) {
        sender.state = turn_on ? NSControlStateValueOff : NSControlStateValueOn;
        [self showFolderHandlerFailure:@"要恢复的那个应用找不到，可能已经被删除。"];
        return;
    }

    NSString *const previous_id = turn_on ? nc::core::FolderHandler::CurrentHandlerBundleID() : nil;

    // NSWorkspace reports success and failure asynchronously - the real reason only
    // exists inside the completion handler, so nothing pretends to be synchronous.
    sender.enabled = NO;
    [NSWorkspace.sharedWorkspace setDefaultApplicationAtURL:app_url
                                          toOpenContentType:type
                                           completionHandler:^(NSError *_error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            sender.enabled = YES;

            if( _error != nil ) {
                sender.state = turn_on ? NSControlStateValueOff : NSControlStateValueOn;
                [self showFolderHandlerFailure:[NSString stringWithFormat:
                    @"系统返回错误：%@（%@ %ld）。",
                    _error.localizedDescription ?: @"未知错误",
                    _error.domain,
                    static_cast<long>(_error.code)]];
                return;
            }

            NSString *const now_id = nc::core::FolderHandler::CurrentHandlerBundleID();
            if( ![now_id isEqualToString:target_id] ) {
                sender.state = turn_on ? NSControlStateValueOff : NSControlStateValueOn;
                [self showFolderHandlerFailure:[NSString stringWithFormat:
                    @"请求被系统接受了，但当前默认程序仍然是 %@。",
                    now_id.length ? now_id : @"(未知)"]];
                return;
            }

            if( turn_on ) {
                if( previous_id.length > 0 && ![previous_id isEqualToString:target_id] )
                    nc::core::FolderHandler::RememberPrevious(previous_id);
                nc::core::FolderHandler::SetEnabled(true);
            }
            else {
                nc::core::FolderHandler::ForgetPrevious();
                nc::core::FolderHandler::SetEnabled(false);
            }
        });
    }];
}

- (NSString *)previousHandlerBundleID
{
    NSString *const stored = nc::core::FolderHandler::StoredPreviousBundleID();
    return stored.length > 0 ? stored : @"com.apple.finder";
}

- (void)showFolderHandlerFailure:(NSString *)_reason
{
    NSAlert *const alert = [NSAlert new];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = @"无法修改文件夹的默认打开方式";
    alert.informativeText = [NSString stringWithFormat:
        @"%@\n\n可以让 Launch Services 重新登记一次，然后重启本应用再试：", _reason];

    NSString *const command = [NSString stringWithFormat:
        @"/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/"
         "LaunchServices.framework/Versions/A/Support/lsregister -f \"%@\"",
        NSBundle.mainBundle.bundlePath];
    m_CommandToCopy = command;

    NSTextField *const field = [NSTextField labelWithString:command];
    field.font = [NSFont monospacedSystemFontOfSize:10 weight:NSFontWeightRegular];
    field.selectable = YES;
    field.lineBreakMode = NSLineBreakByTruncatingMiddle;

    NSButton *const copy = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"doc.on.doc"
                                                                   accessibilityDescription:@"拷贝命令"]
                                              target:self
                                              action:@selector(onCopyCommand:)];
    copy.bordered = NO;
    copy.toolTip = @"拷贝命令到剪贴板";

    NSStackView *const stack = [NSStackView stackViewWithViews:@[ field, copy ]];
    stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    stack.spacing = 6;
    stack.frame = NSMakeRect(0, 0, 430, 24);
    stack.autoresizingMask = NSViewWidthSizable;
    alert.accessoryView = stack;

    [alert runModal];
}

- (void)onCopyCommand:(NSButton *)sender
{
    if( m_CommandToCopy.length == 0 )
        return;
    NSPasteboard *const pasteboard = NSPasteboard.generalPasteboard;
    [pasteboard clearContents];
    [pasteboard setString:m_CommandToCopy forType:NSPasteboardTypeString];
    sender.image = [NSImage imageWithSystemSymbolName:@"checkmark" accessibilityDescription:@"已拷贝"];
    sender.toolTip = @"已拷贝到剪贴板";
}

@end

static PreferencesWindowController *CreatePrefWindow()
{
    const auto tools_storage = []() -> nc::panel::ExternalToolsStorage & { return NCAppDelegate.me.externalTools; };
    const auto app_del = NCAppDelegate.me;
    const auto tabs = @[
        [PreferencesWindowGeneralTab new],
        [PreferencesWindowThemesTab new],
        [PreferencesWindowPanelsTab new],
        [PreferencesWindowSidebarTab new],
        [PreferencesWindowIntegrationTab new],
        [[PreferencesWindowViewerTab alloc] initWithHistory:app_del.internalViewerHistory],
        [[PreferencesWindowExternalEditorsTab alloc] initWithEditorsStorage:app_del.externalEditorsStorage],
        [PreferencesWindowTerminalTab new],
        [PreferencesWindowCompressionTab new],
        [[PreferencesWindowHotkeysTab alloc] initWithToolsStorage:tools_storage
                                          actionsShortcutsManager:app_del.actionsShortcutsManager],
        [[PreferencesWindowToolsTab alloc] initWithToolsStorage:tools_storage],
        [PreferencesWindowLanguageTab new]
    ];
    return [[PreferencesWindowController alloc] initWithControllers:tabs title:@"Preferences"];
}

void ShowPreferencesWindow()
{
    static const auto preferences = CreatePrefWindow();
    [preferences showWindow:nil];
}
