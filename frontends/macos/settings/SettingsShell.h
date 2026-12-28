/*
 * FujiSettingsShell -- the Settings window (Command+,) without its settings:
 * panes chosen from a toolbar, and a window as tall as the pane it shows. The
 * app's SettingsWindow is a subclass that names the panes and builds them.
 *
 * The same file in every FujiNet Go desktop: nothing here is about one machine.
 *
 * Copyright (C) 2026 Thomas Cherryhomes
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#pragma once

#import <Cocoa/Cocoa.h>

@interface FujiSettingsShell : NSObject

/* On the pane it last showed; the first time, the first one. */
- (void)show;
/* One of paneNames; anything else is the first. */
- (void)showPane:(NSString *)name;
/* The pane by itself, for a test with no window server: call it on an object
 * whose window was never shown. */
- (NSView *)paneWithoutWindow:(NSString *)name;

@property (nonatomic, readonly) NSWindow *window;
@property (nonatomic, readonly) NSView *pane;           /* the one shown */
@property (nonatomic, readonly) NSString *shownPane;    /* its name */

/* The window closed after a change that needs the session restarted. */
@property (nonatomic, copy) void (^onRestart)(void);

/* ---- for the subclass ---- */

/* Set when a setting changed that waits for the window to close. */
@property (nonatomic) BOOL wantsRestart;
/* Whether the panes are there to be refreshed. */
@property (nonatomic, readonly) BOOL built;
/* The window follows rows that were shown or hidden. */
- (void)fitWindow;

/* To override. The panes are built each time the window opens, in order. */
+ (NSArray<NSString *> *)paneNames;
- (NSView *)buildPane:(NSString *)name;
/* Every pane is there: hide rows, fill in what changes. */
- (void)panesBuilt;
/* Twice a second while the window is open: hot-plugged gamepads. */
- (void)tick;
/* The app's Help context, "prefs/Machine", for the window. */
- (void)setHelpContext:(NSString *)context;
@end
