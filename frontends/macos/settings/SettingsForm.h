/*
 * FujiSettingsForm -- one pane of the Settings window: labels on the right of
 * their column, controls on one left edge, grey notes under what they explain,
 * and the Help button at the bottom right. Auto Layout throughout; every pane
 * is as wide as the others and as tall as its visible rows.
 *
 * The same file in every FujiNet Go desktop: nothing here is about one machine.
 *
 * Copyright (C) 2026 Thomas Cherryhomes
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#pragma once

#import <Cocoa/Cocoa.h>

@interface FujiSettingsForm : NSView
/* help is the app's round Help button. */
- (instancetype)initWithHelpButton:(NSButton *)help;
/* Each adds a row at the bottom, and returns it so it can be hidden. label is
 * nil for a control that says what it is (a checkbox, a button). */
- (NSGridRow *)addLabel:(NSString *)label control:(NSView *)control;
- (NSGridRow *)addNote:(NSString *)text;
/* Buttons side by side. */
- (NSGridRow *)addButtons:(NSArray<NSButton *> *)buttons;
/* The next row starts a group: more room above it. */
- (void)beginGroup;
/* New text for the row an addNote: returned. */
+ (void)setNote:(NSGridRow *)row text:(NSString *)text;
@end

/* A pop-up with these titles, as wide as every other one. */
NSPopUpButton *FujiSettingsPopUp(NSArray<NSString *> *titles, NSInteger selected,
                                   id target, SEL action);
NSButton *FujiSettingsCheckBox(NSString *title, BOOL checked, id target, SEL action);
NSTextField *FujiSettingsField(NSString *text, NSString *placeholder,
                                 id target, SEL action);
/* 0 to 100. It sends its action while it is dragged. */
NSSlider *FujiSettingsSlider(int value, id target, SEL action);
