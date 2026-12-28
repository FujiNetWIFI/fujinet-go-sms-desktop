/*
 * settings_test: every pane of the Settings window is laid out cleanly on a
 * Master System, a Mark III and a Japanese Master System; the FM rows follow
 * the console; changes that wait for the window restart once when it closes;
 * and the controls still work when it is opened again.
 *
 * Copyright (C) 2026 Thomas Cherryhomes
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import "SettingsWindow.h"
#import "settings/SettingsChecks.h"

#include <string.h>

static void checkFmRows(NSView *machine, int console)
{
    const BOOL unit = console == SMS_CONSOLE_MARK3;
    check(toggle(machine, @"FM Sound Unit fitted") == unit, @"the FM Sound Unit is the Mark III's");
    if (unit) check(toggle(machine, @"FM Sound Unit fitted"), @"it can be fitted again");
    check(shows(machine, @"YM2413 built in") == (console == SMS_CONSOLE_SMSJ),
          @"the YM2413 is built into the Japanese console");
}

static void test(BOOL window, NSString *config, NSString *data, NSString *folder)
{
    smssession_paths paths;
    memset(&paths, 0, sizeof paths);
    paths.config_dir = config.fileSystemRepresentation;
    paths.data_dir = data.fileSystemRepresentation;
    paths.fujinet_lib = "";
    smssession *session = smssession_new(&paths);
    check(session != NULL, @"a session");
    if (!session) return;

    __block int restarts = 0, displays = 0, opened = 0;
    SMSSettingsWindow *settings = [[SMSSettingsWindow alloc] initWithSession:session];
    settings.onRestart = ^{ restarts++; };
    settings.onDisplay = ^{ displays++; };
    settings.onControls = ^(BOOL open) { opened += open; };

    const int consoles[] = { SMS_CONSOLE_SMS1, SMS_CONSOLE_MARK3, SMS_CONSOLE_SMSJ };
    for (int i = 0; i < 3; i++) {
        if (window) [settings showPane:@"Machine"];
        NSView *machine = window ? settings.pane : [settings paneWithoutWindow:@"Machine"];
        const CGFloat top = NSMaxY(settings.window.frame);
        const CGFloat tall = machine.fittingSize.height;
        if (i > 0) {
            check(choose(machine, @(sms_console_name(consoles[i]))), @"the console can be chosen");
            check(machine.fittingSize.height != tall, @"the pane follows the console's rows");
            if (window) check(NSMaxY(settings.window.frame) == top, @"the top edge stays still");
        }
        checkFmRows(machine, consoles[i]);
        checkPanes(settings, window, folder, @(sms_console_id(consoles[i])));
    }

    if (window) {
        check(restarts == 0, @"nothing restarts while the window is open");
        [settings.window close];
        check(restarts == 1, @"closing restarts once");
        [settings showPane:@"Display"];
        check(choose(settings.pane, @"Square pixels") && displays == 1 &&
              smssession_get_int(session, "aspect", 0) == 1, @"the aspect ratio applies at once");
        smssession_set_int(session, "smooth", 1);
        [settings refreshDisplay];
        check(toggle(settings.pane, @"Smooth scaling") && smssession_get_int(session, "smooth", 1) == 0,
              @"the pane followed the View menu");
        [settings showPane:@"Input"];
        check(toggle(settings.pane, @"Open Controllers") && opened == 1,
              @"the Input pane works after the window was closed");
        [settings.window close];
        check(restarts == 1, @"closing with nothing to apply restarts nothing");
    }
    smssession_free(session);
}

int main(int argc, const char *argv[])
{
    return settingsTestMain(argc, argv, test);
}
