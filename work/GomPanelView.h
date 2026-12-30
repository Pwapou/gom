#import <Cocoa/Cocoa.h>

@class GomEngine;
@class PowerSwitch;

NS_ASSUME_NONNULL_BEGIN

@protocol GomPanelViewDelegate <NSObject>
- (void)panelDidTogglePower:(id)sender;
- (void)panelDidSelectDurationTag:(NSInteger)tag;
- (void)panelDidToggleScreen:(BOOL)enabled;
- (void)panelDidRequestSettings:(id)sender;
- (void)panelDidRequestExtend:(id)sender;
- (void)panelDidRequestQuit:(id)sender;
@end

@interface GomPanelView : NSView

@property (nonatomic, weak, nullable) id<GomPanelViewDelegate> delegate;
@property (nonatomic, readonly) NSPopUpButton *durationMenu;

- (void)updateWithEngine:(GomEngine *)engine;

@end

NS_ASSUME_NONNULL_END
