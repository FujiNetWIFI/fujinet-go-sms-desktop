/*
 * SMSSettingsWindow -- the Settings window: Machine, Display, Audio, Input and
 * FujiNet. See SettingsWindow.m, and settings/SettingsShell.h for the window.
 *
 * Copyright (C) 2026 Thomas Cherryhomes
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#pragma once

#import "settings/SettingsShell.h"

#include "smssession.h"

@interface SMSSettingsWindow : FujiSettingsShell
- (instancetype)initWithSession:(smssession *)session;

/* The aspect ratio or the smoothing changed: the picture follows at once. */
@property (nonatomic, copy) void (^onDisplay)(void);
/* Import BIOS: asks for a file and imports it. The image's index, or -1. */
@property (nonatomic, copy) int (^onImportBios)(void);
/* YES: open the Controllers window. NO: the default controls were restored. */
@property (nonatomic, copy) void (^onControls)(BOOL open);
@property (nonatomic, copy) void (^onWebUI)(void);

/* The View menu, or a file dropped on the window, changed what is shown. */
- (void)refreshDisplay;
- (void)refreshMachine;
@end
