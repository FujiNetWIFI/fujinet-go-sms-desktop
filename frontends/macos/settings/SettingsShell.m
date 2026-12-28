/*
 * FujiSettingsShell -- see SettingsShell.h.
 *
 * Copyright (C) 2026 Thomas Cherryhomes
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import "SettingsShell.h"

@interface FujiSettingsShell () <NSWindowDelegate, NSToolbarDelegate>
@end

@implementation FujiSettingsShell {
    NSWindow *_window;
    NSDictionary<NSString *, NSView *> *_panes;
    NSString *_shown;
    NSTimer *_timer;
}

@synthesize window = _window, shownPane = _shown;

- (instancetype)init
{
    self = [super init];
    if (!self) return nil;
    _shown = [self.class paneNames].firstObject;
    return self;
}

- (void)dealloc
{
    [_timer invalidate];
}

+ (NSArray<NSString *> *)paneNames { return @[]; }
- (NSView *)buildPane:(NSString *)name { (void)name; return nil; }
- (void)panesBuilt {}
- (void)tick {}
- (void)setHelpContext:(NSString *)context { (void)context; }

- (NSView *)pane { return _panes[_shown]; }
- (BOOL)built { return _panes != nil; }

/* ---- the window ---------------------------------------------------------- */

- (void)buildPanes
{
    for (NSView *old in _panes.allValues)
        [old removeFromSuperview];
    NSMutableDictionary<NSString *, NSView *> *panes = [NSMutableDictionary dictionary];
    for (NSString *name in [self.class paneNames])
        panes[name] = [self buildPane:name];
    _panes = panes;
    [self panesBuilt];
}

- (void)buildWindow
{
    _window = [[NSWindow alloc]
        initWithContentRect:NSMakeRect(0, 0, 540, 400)
                  styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                    backing:NSBackingStoreBuffered
                      defer:NO];
    _window.releasedWhenClosed = NO;
    _window.delegate = self;
    NSToolbar *toolbar = [[NSToolbar alloc] initWithIdentifier:@"FujiSettings"];
    toolbar.delegate = self;
    toolbar.allowsUserCustomization = NO;
    toolbar.displayMode = NSToolbarDisplayModeIconAndLabel;
    _window.toolbarStyle = NSWindowToolbarStylePreference;
    _window.toolbar = toolbar;
    toolbar.selectedItemIdentifier = _shown;
    /* the toolbar takes its height now, not once the window is on the screen,
     * where it would move the top edge */
    [_window layoutIfNeeded];
    [_window displayIfNeeded];
}

/* The window takes the pane's size; its top edge stays where it is. */
- (void)fitWindow
{
    NSView *content = _window.contentView;
    if (!content) return;
    [self.pane layoutSubtreeIfNeeded];
    const NSSize want = self.pane.fittingSize;
    const CGFloat wider = want.width - NSWidth(content.frame);
    const CGFloat taller = want.height - NSHeight(content.frame);
    if (wider == 0 && taller == 0) return;
    NSRect frame = _window.frame;
    frame.size.width += wider;
    frame.size.height += taller;
    frame.origin.y -= taller;
    const BOOL animate = _window.visible &&
        !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    [_window setFrame:frame display:YES animate:animate];
}

- (void)selectPane:(NSString *)name
{
    if (![[self.class paneNames] containsObject:name])
        name = [self.class paneNames].firstObject;
    [_window makeFirstResponder:nil];    /* commit a field edit */
    [self.pane removeFromSuperview];
    _shown = [name copy];
    _window.title = _shown;
    _window.toolbar.selectedItemIdentifier = _shown;
    [self setHelpContext:[@"prefs/" stringByAppendingString:_shown]];
    [self fitWindow];

    /* Not tied to the bottom: the window's size is fitWindow's to set. */
    NSView *content = _window.contentView, *pane = self.pane;
    [content addSubview:pane];
    [NSLayoutConstraint activateConstraints:@[
        [pane.topAnchor constraintEqualToAnchor:content.topAnchor],
        [pane.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
    ]];
    [_window recalculateKeyViewLoop];
}

- (void)toolbarPicked:(NSToolbarItem *)sender
{
    if (![sender.itemIdentifier isEqual:_shown])
        [self selectPane:sender.itemIdentifier];
}

- (void)show
{
    [self showPane:_shown];
}

- (void)showPane:(NSString *)name
{
    const BOOL first = _window == nil;
    if (first) [self buildWindow];
    if (!_window.visible) {
        [self buildPanes];               /* the store may have changed since */
        [self selectPane:name];
        if (first) [_window center];
        [self startTimer];
    } else if (![name isEqual:_shown]) {
        [self selectPane:name];
    }
    [_window makeKeyAndOrderFront:nil];
}

- (NSView *)paneWithoutWindow:(NSString *)name
{
    if (!_panes) [self buildPanes];
    return _panes[name];
}

- (void)startTimer
{
    __weak FujiSettingsShell *weakSelf = self;
    [_timer invalidate];
    _timer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        [weakSelf tick];
    }];
    _timer.tolerance = 0.25;
}

- (void)windowWillClose:(NSNotification *)note
{
    (void)note;
    [_window makeFirstResponder:nil];    /* commit a field edit */
    [_timer invalidate];
    _timer = nil;
    if (!_wantsRestart) return;
    _wantsRestart = NO;
    if (_onRestart) _onRestart();
}

/* ---- the toolbar --------------------------------------------------------- */

+ (NSString *)symbolFor:(NSString *)pane
{
    NSDictionary<NSString *, NSString *> *symbols = @{
        @"Machine": @"desktopcomputer",
        @"Display": @"display",
        @"Audio":   @"speaker.wave.2",
        @"Input":   @"gamecontroller",
        @"FujiNet": @"network",
        @"ROMs":    @"memorychip",
    };
    return symbols[pane] ?: @"gearshape";
}

- (NSToolbarItem *)toolbar:(NSToolbar *)toolbar
     itemForItemIdentifier:(NSToolbarItemIdentifier)identifier
 willBeInsertedIntoToolbar:(BOOL)flag
{
    (void)toolbar;
    (void)flag;
    if (![[self.class paneNames] containsObject:identifier]) return nil;
    NSToolbarItem *item = [[NSToolbarItem alloc] initWithItemIdentifier:identifier];
    item.label = identifier;
    item.image = [NSImage imageWithSystemSymbolName:[FujiSettingsShell symbolFor:identifier]
                           accessibilityDescription:identifier];
    item.target = self;
    item.action = @selector(toolbarPicked:);
    return item;
}

- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers:(NSToolbar *)toolbar
{
    (void)toolbar;
    return [self.class paneNames];
}

- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers:(NSToolbar *)toolbar
{
    (void)toolbar;
    return [self.class paneNames];
}

- (NSArray<NSToolbarItemIdentifier> *)toolbarSelectableItemIdentifiers:(NSToolbar *)toolbar
{
    (void)toolbar;
    return [self.class paneNames];
}
@end
