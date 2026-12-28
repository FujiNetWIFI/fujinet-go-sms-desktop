/*
 * SMSSettingsWindow -- see SettingsWindow.h.
 *
 * Same keys and defaults as the other frontends' Preferences, so a machine
 * configured in one comes up the same in another. The picture, the volume, the
 * analog stick and the gamepads' players apply at once; the console, its BIOS
 * and FM power-cycle the machine, and audio, gamepads and FujiNet on or off
 * restart the session, when the window closes (smssession_restart does
 * whichever the changes need).
 *
 * Copyright (C) 2026 Thomas Cherryhomes
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import "SettingsWindow.h"

#import "help/HelpWindow.h"
#import "settings/SettingsForm.h"

#include <string.h>

@implementation SMSSettingsWindow {
    smssession *_session;

    NSPopUpButton *_bios;
    NSButton *_unit, *_mutes;
    NSTextField *_fmText;
    NSGridRow *_importRow, *_unitRow, *_mutesRow, *_fmRow, *_patchNote;

    NSPopUpButton *_aspect;
    NSButton *_smooth;

    NSPopUpButton *_padList, *_padPort;
    unsigned _padGeneration;

    NSTextField *_address;
    NSGridRow *_webNote;
}

+ (NSArray<NSString *> *)paneNames
{
    return @[ @"Machine", @"Display", @"Audio", @"Input", @"FujiNet" ];
}

- (instancetype)initWithSession:(smssession *)session
{
    self = [super init];
    if (!self) return nil;
    _session = session;
    return self;
}

- (void)setHelpContext:(NSString *)context
{
    SMSSetHelpContext(self.window, context);
}

- (FujiSettingsForm *)form
{
    return [[FujiSettingsForm alloc] initWithHelpButton:SMSHelpButton(nil)];
}

/* A checkbox for a setting that waits for the window to close. */
- (NSButton *)box:(NSString *)title key:(const char *)key fallback:(int)def
{
    NSButton *box = FujiSettingsCheckBox(title, smssession_get_int(_session, key, def) != 0,
                                         self, @selector(boxChanged:));
    box.identifier = @(key);
    return box;
}

- (void)boxChanged:(NSButton *)sender
{
    const int checked = sender.state == NSControlStateValueOn;
    smssession_set_int(_session, sender.identifier.UTF8String, checked);
    self.wantsRestart = YES;
    if (sender == _unit) _mutes.enabled = checked != 0;
    if ([sender.identifier isEqual:@"fujinet_external"]) _address.enabled = checked != 0;
}

/* ---- Machine ------------------------------------------------------------- */

/* The console the settings name: what the next restart boots, and ahead of
 * smssession_console() while a change is pending. */
- (int)console
{
    const int console = smssession_get_int(_session, "console", SMS_CONSOLE_SMS1);
    return console >= 0 && console < SMS_CONSOLE_COUNT ? console : SMS_CONSOLE_SMS1;
}

- (void)consoleChanged:(NSPopUpButton *)sender
{
    if ((int)sender.indexOfSelectedItem == [self console]) return;
    smssession_set_int(_session, "console", (int)sender.indexOfSelectedItem);
    self.wantsRestart = YES;
    [self refreshMachine];
}

- (void)biosChanged:(NSPopUpButton *)sender
{
    NSString *name = sender.selectedItem.representedObject;
    smssession_set_console_bios(_session, [self console], name ? name.UTF8String : "");
    sender.toolTip = sender.titleOfSelectedItem;     /* the long names are cut off */
    self.wantsRestart = YES;
}

/* An image that fits the console chosen here becomes its BIOS. */
- (void)importBios:(id)sender
{
    (void)sender;
    const int idx = _onImportBios ? _onImportBios() : -1;
    if (idx < 0) return;
    const int console = [self console];
    const sms_bios_info *info = smssession_bios_info(idx);
    if (info && ((info->consoles >> console) & 1u))
        smssession_set_console_bios(_session, console, info->name);
    self.wantsRestart = YES;
    [self refreshMachine];
}

- (void)addBios:(NSString *)title name:(NSString *)name
{
    [_bios addItemWithTitle:title];
    _bios.lastItem.representedObject = name;
}

/* The console's BIOS choices: every imported image that fits it. */
- (void)refreshBiosFor:(int)console
{
    [_bios removeAllItems];
    const BOOL socket = sms_console_has_bios_socket(console) != 0;
    _bios.enabled = socket;
    if (!socket) {
        [self addBios:@"None (no BIOS socket)" name:@""];
        return;
    }
    const char *current = smssession_console_bios(_session, console);
    NSInteger selected = 0;
    [self addBios:@"None (boot the cartridge)" name:@""];
    /* <= count: the custom image sits just past the table */
    for (int i = 0; i <= smssession_bios_count(); i++) {
        const sms_bios_info *info = smssession_bios_info(i);
        if (!info || !((info->consoles >> console) & 1u) || !smssession_bios_available(_session, i))
            continue;
        [self addBios:@(info->desc) name:@(info->name)];
        if (current && !strcmp(current, info->name)) selected = _bios.numberOfItems - 1;
    }
    /* A choice whose image has gone from the ROM directory: say so rather than
     * pretend it is None. */
    if (current && current[0] && selected == 0) {
        [self addBios:[NSString stringWithFormat:@"%s (not imported)", current] name:@(current)];
        selected = _bios.numberOfItems - 1;
    }
    [_bios selectItemAtIndex:selected];
    _bios.toolTip = _bios.titleOfSelectedItem;
}

- (void)refreshMachine
{
    if (!self.built) return;
    const int console = [self console];
    [self refreshBiosFor:console];

    /* The Mark III takes the FM Sound Unit; the Japanese Master System has the
     * YM2413 built in; the others have no FM at all. */
    const BOOL unit = console == SMS_CONSOLE_MARK3;
    const BOOL has = sms_console_has_fm(console) != 0;
    _importRow.hidden = !sms_console_has_bios_socket(console) && !has;
    _unitRow.hidden = !unit;
    _mutesRow.hidden = !unit;
    _mutes.enabled = _unit.state == NSControlStateValueOn;
    _fmRow.hidden = unit;
    _fmText.stringValue = has ? @"YM2413 built in" : @"None on this console";

    const int patches = smssession_bios_find("ym2413");
    _patchNote.hidden = !has;
    [FujiSettingsForm setNote:_patchNote text:
        patches >= 0 && smssession_bios_available(_session, patches)
            ? @"The YM2413's instrument ROM is imported: FM plays its patches."
            : @"The YM2413's instrument ROM is not imported: FM plays built-in patches. "
              @"Import BIOS takes it too."];
    [self fitWindow];
}

- (NSView *)buildMachinePane
{
    FujiSettingsForm *form = [self form];
    NSMutableArray<NSString *> *consoles = [NSMutableArray array];
    for (int i = 0; sms_console_name(i); i++) [consoles addObject:@(sms_console_name(i))];

    [form addLabel:@"Console"
           control:FujiSettingsPopUp(consoles, [self console], self, @selector(consoleChanged:))];
    [form beginGroup];
    _bios = FujiSettingsPopUp(@[], 0, self, @selector(biosChanged:));
    [form addLabel:@"BIOS" control:_bios];
    _importRow = [form addButtons:@[
        [NSButton buttonWithTitle:@"Import BIOS\u2026" target:self action:@selector(importBios:)] ]];

    [form beginGroup];
    _unit = [self box:@"FM Sound Unit fitted" key:"fm_unit" fallback:1];
    _mutes = [self box:@"FM mutes the PSG" key:"fm_unit_mutes_psg" fallback:0];
    _fmText = [NSTextField labelWithString:@""];
    _unitRow = [form addLabel:@"FM sound" control:_unit];
    _mutesRow = [form addLabel:nil control:_mutes];
    [form beginGroup];
    _fmRow = [form addLabel:@"FM sound" control:_fmText];
    _patchNote = [form addNote:@""];

    [form beginGroup];
    [form addNote:@"These power-cycle the console when this window closes."];
    return form;
}

/* ---- Display ------------------------------------------------------------- */

- (void)displayChanged:(id)sender
{
    (void)sender;
    smssession_set_int(_session, "aspect", (int)_aspect.indexOfSelectedItem);
    smssession_set_int(_session, "smooth", _smooth.state == NSControlStateValueOn);
    if (_onDisplay) _onDisplay();
}

- (void)refreshDisplay
{
    if (!self.built) return;
    [_aspect selectItemAtIndex:smssession_get_int(_session, "aspect", 0) != 0];
    _smooth.state = smssession_get_int(_session, "smooth", 0) ? NSControlStateValueOn
                                                             : NSControlStateValueOff;
}

- (NSView *)buildDisplayPane
{
    FujiSettingsForm *form = [self form];
    _aspect = FujiSettingsPopUp(@[ @"TV (8:7 pixels, 1.39:1 on PAL)", @"Square pixels" ], 0,
                                self, @selector(displayChanged:));
    [form addLabel:@"Aspect ratio" control:_aspect];
    _smooth = FujiSettingsCheckBox(@"Smooth scaling", NO, self, @selector(displayChanged:));
    [form addLabel:nil control:_smooth];
    [form addNote:@"These apply at once. They are in the View menu too."];
    return form;
}

/* ---- Audio --------------------------------------------------------------- */

- (void)volumeChanged:(NSSlider *)sender
{
    smssession_set_volume(_session, (int)sender.integerValue);
}

- (NSView *)buildAudioPane
{
    FujiSettingsForm *form = [self form];
    [form addLabel:@"Volume"
           control:FujiSettingsSlider(smssession_get_int(_session, "volume", 100),
                                      self, @selector(volumeChanged:))];
    [form addNote:@"Applies at once."];
    [form beginGroup];
    [form addLabel:nil control:[self box:@"Enable audio" key:"enable_audio" fallback:1]];
    [form addNote:@"Restarts the session when this window closes."];
    return form;
}

/* ---- Input --------------------------------------------------------------- */

- (void)refreshPadList
{
    const NSInteger keep = _padList.indexOfSelectedItem;
    const int count = smssession_gamepad_count(_session);
    _padGeneration = smssession_gamepad_generation(_session);
    [_padList removeAllItems];
    for (int i = 0; i < count; i++) {
        char name[128] = "";
        smssession_gamepad_name(_session, i, name, sizeof name);
        const int port = smssession_gamepad_effective_port(_session, i);
        NSString *plays = port >= 0 ? [NSString stringWithFormat:@"player %d", port + 1] : @"unused";
        /* to the menu, which keeps two of the same name */
        [_padList.menu addItemWithTitle:[NSString stringWithFormat:@"%@ (%@)",
                                            [NSString stringWithUTF8String:name] ?: @"Gamepad", plays]
                                 action:nil keyEquivalent:@""];
    }
    if (count == 0)
        [_padList addItemWithTitle:@"No gamepads connected"];
    _padList.enabled = count > 0;
    _padPort.enabled = count > 0;
    [_padList selectItemAtIndex:keep >= 0 && keep < count ? keep : 0];
    [self padSelected:_padList];
}

- (void)padSelected:(id)sender
{
    (void)sender;
    const NSInteger pad = _padList.indexOfSelectedItem;
    const BOOL there = pad >= 0 && pad < smssession_gamepad_count(_session);
    [_padPort selectItemAtIndex:there ? smssession_gamepad_assignment(_session, (int)pad) + 1 : 0];
}

- (void)padPortChanged:(id)sender
{
    (void)sender;
    const NSInteger pad = _padList.indexOfSelectedItem;
    if (pad >= 0 && pad < smssession_gamepad_count(_session))
        smssession_gamepad_assign(_session, (int)pad, (int)_padPort.indexOfSelectedItem - 1);
    [self refreshPadList];
}

- (void)analogChanged:(NSButton *)sender
{
    smssession_set_analog(_session, sender.state == NSControlStateValueOn);
}

- (void)resetControls:(id)sender
{
    (void)sender;
    smssession_bindings_reset(_session);
    if (_onControls) _onControls(NO);
}

- (void)openControllers:(id)sender
{
    (void)sender;
    if (_onControls) _onControls(YES);
}

- (NSView *)buildInputPane
{
    FujiSettingsForm *form = [self form];
    [form addLabel:nil control:[self box:@"Enable gamepads" key:"enable_gamepad" fallback:1]];
    [form addNote:@"Restarts the session when this window closes."];

    [form beginGroup];
    _padList = FujiSettingsPopUp(@[], 0, self, @selector(padSelected:));
    [form addLabel:@"Gamepad" control:_padList];
    _padPort = FujiSettingsPopUp(@[ @"Automatic", @"Player 1", @"Player 2" ], 0,
                                 self, @selector(padPortChanged:));
    [form addLabel:@"Plays as" control:_padPort];
    [form addLabel:nil control:FujiSettingsCheckBox(@"Left stick drives the D-pad",
        smssession_get_int(_session, "analog_joystick", 1) != 0, self, @selector(analogChanged:))];
    [form addNote:@"These apply at once."];

    [form beginGroup];
    [form addButtons:@[
        [NSButton buttonWithTitle:@"Open Controllers" target:self action:@selector(openControllers:)],
        [NSButton buttonWithTitle:@"Reset Controls" target:self action:@selector(resetControls:)],
    ]];
    [form addNote:@"Keys and gamepad buttons are mapped in the Controllers window (F9). "
                  @"Reset Controls puts the defaults back."];
    return form;
}

/* ---- FujiNet ------------------------------------------------------------- */

/* Valid text (or none, meaning 127.0.0.1:11508) is saved; anything else is
 * shown in red and not saved. */
- (void)addressChanged:(NSTextField *)sender
{
    NSString *text = [sender.stringValue stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet];
    char host[64];
    int port;
    if (smssession_parse_hostport(text.UTF8String, host, sizeof host, &port) != 0) {
        sender.textColor = NSColor.systemRedColor;
        return;
    }
    sender.textColor = NSColor.controlTextColor;
    if (strcmp(text.UTF8String, smssession_get_str(_session, "fujinet_external_addr", "")) == 0)
        return;
    smssession_set_str(_session, "fujinet_external_addr", text.UTF8String);
    self.wantsRestart = YES;
}

- (void)openWebUI:(id)sender
{
    (void)sender;
    if (_onWebUI) _onWebUI();
}

- (void)refreshWebUI
{
    const char *url = smssession_fujinet_webui_url(_session);
    [FujiSettingsForm setNote:_webNote text:
        smssession_fujinet_external(_session) ? @"The FujiNet is external."
        : smssession_fujinet_running(_session) && url && url[0] ? @(url)
        : @"The FujiNet is not running."];
}

- (NSView *)buildFujiNetPane
{
    FujiSettingsForm *form = [self form];
    [form addLabel:nil control:[self box:@"Enable FujiNet" key:"enable_fujinet" fallback:1]];
    [form beginGroup];
    [form addLabel:nil control:[self box:@"Use external FujiNet" key:"fujinet_external" fallback:0]];
    [form addNote:@"Skips the built-in FujiNet and dials another one."];
    _address = FujiSettingsField(@(smssession_get_str(_session, "fujinet_external_addr", "")),
                                 @"127.0.0.1:11508", self, @selector(addressChanged:));
    _address.enabled = smssession_get_int(_session, "fujinet_external", 0) != 0;
    [form addLabel:@"Address:port" control:_address];
    [form addNote:@"Where the other FujiNet's BoIP listener is."];
    [form beginGroup];
    [form addNote:@"These restart the session when this window closes."];

    [form beginGroup];
    [form addLabel:@"Web UI" control:[NSButton buttonWithTitle:@"Open" target:self
                                                        action:@selector(openWebUI:)]];
    _webNote = [form addNote:@""];
    return form;
}

/* ---- the window's -------------------------------------------------------- */

- (NSView *)buildPane:(NSString *)name
{
    if ([name isEqual:@"Machine"]) return [self buildMachinePane];
    if ([name isEqual:@"Display"]) return [self buildDisplayPane];
    if ([name isEqual:@"Audio"]) return [self buildAudioPane];
    if ([name isEqual:@"Input"]) return [self buildInputPane];
    return [self buildFujiNetPane];
}

- (void)panesBuilt
{
    [self refreshMachine];
    [self refreshDisplay];
    [self refreshPadList];
    [self refreshWebUI];
}

- (void)tick
{
    if (smssession_gamepad_generation(_session) != _padGeneration)
        [self refreshPadList];
}
@end
