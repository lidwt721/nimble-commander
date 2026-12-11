// Copyright (C) 2016-2021 Michael Kazakov. Subject to GNU General Public License version 3.
#pragma once

@interface PanelListViewTableView : NSTableView

// 2.1.55: called when the triangle in front of a folder is clicked.
@property(nonatomic, copy) void (^onDisclosureClick)(NSInteger row);

+ (void)drawVerticalSeparatorForView:(NSView *)_view;

@end
