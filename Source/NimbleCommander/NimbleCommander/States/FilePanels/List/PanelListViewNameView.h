// Copyright (C) 2016-2024 Michael Kazakov. Subject to GNU General Public License version 3.
#pragma once

#include <Cocoa/Cocoa.h>
#include <Utility/Tags.h>
#include <span>

@class NCPanelViewFieldEditor;

@interface PanelListViewNameView : NSView

@property(nonatomic) NSImage *icon;

// 2.1.57: whether the reveal chevron is shown is derived from the row's item itself, so
// a brand-new and a recycled row view can never disagree.

// Local coordinates; true when the point lands on that chevron.
- (bool)disclosureHitTest:(NSPoint)_position;

- (void)setFilename:(NSString *)_filename andTags:(std::span<const nc::utility::Tags::Tag>)_tags;

- (void)buildPresentation;

- (void)setupFieldEditor:(NCPanelViewFieldEditor *)_editor;

- (bool)dragAndDropHitTest:(NSPoint)_position; // local coordinates

@end
