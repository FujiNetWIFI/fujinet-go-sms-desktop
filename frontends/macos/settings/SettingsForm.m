/*
 * FujiSettingsForm -- see SettingsForm.h.
 *
 * Copyright (C) 2026 Thomas Cherryhomes
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import "SettingsForm.h"

#define MARGIN      20.0
#define LABEL_W     140.0
#define COLUMN_GAP  10.0
#define FIELD_W     360.0       /* the notes' width: the column's */
#define CONTROL_W   300.0       /* pop-ups, text fields and sliders */
#define NOTE_GAP    5.0         /* above a note */
#define ROW_GAP     10.0        /* above a control */
#define GROUP_GAP   22.0        /* above a group's first control */

@implementation FujiSettingsForm {
    NSGridView *_grid;
    BOOL _group;
}

- (instancetype)initWithHelpButton:(NSButton *)help
{
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;

    _grid = [NSGridView gridViewWithNumberOfColumns:2 rows:0];
    _grid.translatesAutoresizingMaskIntoConstraints = NO;
    _grid.rowSpacing = 0;            /* each row brings its own */
    _grid.columnSpacing = COLUMN_GAP;
    _grid.rowAlignment = NSGridRowAlignmentFirstBaseline;
    [_grid columnAtIndex:0].width = LABEL_W;
    [_grid columnAtIndex:0].xPlacement = NSGridCellPlacementTrailing;
    [_grid columnAtIndex:1].width = FIELD_W;
    [_grid columnAtIndex:1].xPlacement = NSGridCellPlacementLeading;
    [self addSubview:_grid];

    help.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:help];

    [NSLayoutConstraint activateConstraints:@[
        [self.widthAnchor constraintEqualToConstant:MARGIN + LABEL_W + COLUMN_GAP + FIELD_W + MARGIN],
        [_grid.topAnchor constraintEqualToAnchor:self.topAnchor constant:MARGIN],
        [_grid.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:MARGIN],
        [help.topAnchor constraintEqualToAnchor:_grid.bottomAnchor constant:ROW_GAP],
        [help.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-MARGIN],
        [help.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-MARGIN],
    ]];
    return self;
}

- (NSGridRow *)addRow:(NSArray<NSView *> *)views gap:(CGFloat)gap
{
    NSGridRow *row = [_grid addRowWithViews:views];
    if (_grid.numberOfRows > 1)
        row.topPadding = _group ? GROUP_GAP : gap;
    _group = NO;
    return row;
}

- (NSGridRow *)addLabel:(NSString *)label control:(NSView *)control
{
    NSView *left = label ? [NSTextField labelWithString:label] : [NSGridCell emptyContentView];
    NSGridRow *row = [self addRow:@[ left, control ] gap:ROW_GAP];
    if ([control isKindOfClass:[NSSlider class]]) {     /* it has no baseline */
        row.rowAlignment = NSGridRowAlignmentNone;
        row.yPlacement = NSGridCellPlacementCenter;
    }
    return row;
}

- (NSGridRow *)addButtons:(NSArray<NSButton *> *)buttons
{
    return [self addLabel:nil control:[NSStackView stackViewWithViews:buttons]];
}

- (NSGridRow *)addNote:(NSString *)text
{
    NSTextField *note = [NSTextField wrappingLabelWithString:text];
    note.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
    note.textColor = NSColor.secondaryLabelColor;
    note.selectable = NO;
    note.preferredMaxLayoutWidth = FIELD_W;
    [note.widthAnchor constraintEqualToConstant:FIELD_W].active = YES;
    return [self addRow:@[ [NSGridCell emptyContentView], note ] gap:NOTE_GAP];
}

+ (void)setNote:(NSGridRow *)row text:(NSString *)text
{
    ((NSTextField *)[row cellAtIndex:1].contentView).stringValue = text;
}

- (void)beginGroup
{
    _group = YES;
}
@end

NSPopUpButton *FujiSettingsPopUp(NSArray<NSString *> *titles, NSInteger selected,
                                   id target, SEL action)
{
    NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [popup addItemsWithTitles:titles];
    if (selected >= 0 && selected < popup.numberOfItems)
        [popup selectItemAtIndex:selected];
    popup.target = target;
    popup.action = action;
    [popup.widthAnchor constraintEqualToConstant:CONTROL_W].active = YES;
    return popup;
}

NSButton *FujiSettingsCheckBox(NSString *title, BOOL checked, id target, SEL action)
{
    NSButton *box = [NSButton checkboxWithTitle:title target:target action:action];
    box.state = checked ? NSControlStateValueOn : NSControlStateValueOff;
    return box;
}

NSTextField *FujiSettingsField(NSString *text, NSString *placeholder,
                                 id target, SEL action)
{
    NSTextField *field = [NSTextField textFieldWithString:text];
    field.placeholderString = placeholder;
    field.target = target;
    field.action = action;
    [field.cell setSendsActionOnEndEditing:YES];
    [field.widthAnchor constraintEqualToConstant:CONTROL_W].active = YES;
    return field;
}

NSSlider *FujiSettingsSlider(int value, id target, SEL action)
{
    NSSlider *slider = [NSSlider sliderWithValue:value minValue:0 maxValue:100
                                          target:target action:action];
    [slider.widthAnchor constraintEqualToConstant:CONTROL_W].active = YES;
    return slider;
}
