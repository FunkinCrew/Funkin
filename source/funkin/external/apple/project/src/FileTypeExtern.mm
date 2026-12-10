#include "FileTypeExtern.hpp"
#import <Foundation/Foundation.h>

#if TARGET_OS_OSX
#import <ApplicationServices/ApplicationServices.h>
#endif

static FileTypeCallback fileTypeCallback = nullptr;

static NSMutableArray<NSString *> *pendingFiles = nil;

#if TARGET_OS_OSX
static NSString *GetTypeIdentifier(const char *typeSuffix)
{
  NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];

  if (bundleID == nil || typeSuffix == NULL)
  {
    return nil;
  }

  return [NSString stringWithFormat:@"%@.%s", bundleID, typeSuffix];
}

@interface FunkinFileTypeListener : NSObject
+ (instancetype)shared;
- (void)install;
- (void)handleOpenDocumentsEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)replyEvent;
@end

@implementation FunkinFileTypeListener

+ (void)load
{
  [[NSNotificationCenter defaultCenter] addObserverForName:@"NSApplicationWillFinishLaunchingNotification"
                                                    object:nil
                                                     queue:nil
                                                usingBlock:^(NSNotification *notification) {
                                                  [[FunkinFileTypeListener shared] install];
                                                }];
}

- (void)install
{
  [[NSAppleEventManager sharedAppleEventManager] setEventHandler:self
                                                     andSelector:@selector(handleOpenDocumentsEvent:withReplyEvent:)
                                                   forEventClass:kCoreEventClass
                                                      andEventID:kAEOpenDocuments];
}

+ (instancetype)shared
{
  static FunkinFileTypeListener *instance = nil;
  static dispatch_once_t onceToken;

  dispatch_once(&onceToken, ^{
    instance = [[FunkinFileTypeListener alloc] init];
  });

  return instance;
}

- (void)handleOpenDocumentsEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)replyEvent
{
  NSAppleEventDescriptor *list = [event paramDescriptorForKeyword:keyDirectObject];

  if (list == nil)
  {
    return;
  }

  // A single file arrives as the descriptor itself rather than a list of one.
  NSInteger count = [list numberOfItems];
  NSInteger first = count == 0 ? 0 : 1;

  for (NSInteger i = first; i <= count; i++)
  {
    NSAppleEventDescriptor *item = [(count == 0 ? list : [list descriptorAtIndex:i]) coerceToDescriptorType:typeFileURL];

    if (item == nil)
    {
      continue;
    }
    NSString *urlString = [[NSString alloc] initWithData:[item data] encoding:NSUTF8StringEncoding];

    if (urlString == nil)
    {
      continue;
    }

    NSString *path = [[NSURL URLWithString:urlString] path];

    if (path == nil)
    {
      continue;
    }

    if (fileTypeCallback != nullptr)
    {
      fileTypeCallback([path UTF8String]);
      continue;
    }

    if (pendingFiles == nil)
    {
      pendingFiles = [[NSMutableArray alloc] init];
    }

    [pendingFiles addObject:path];
  }
}

@end
#endif

bool Apple_FileType_Register(const char *typeSuffix)
{
#if TARGET_OS_OSX
  NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
  NSString *typeID = GetTypeIdentifier(typeSuffix);

  if (bundleID == nil || typeID == nil)
  {
    return false;
  }

  #pragma clang diagnostic push
  #pragma clang diagnostic ignored "-Wdeprecated-declarations"
  OSStatus status = LSSetDefaultRoleHandlerForContentType((__bridge CFStringRef)typeID, kLSRolesAll, (__bridge CFStringRef)bundleID);
  #pragma clang diagnostic pop

  return status == noErr;
#else
  return false;
#endif
}

bool Apple_FileType_IsRegistered(const char *typeSuffix)
{
#if TARGET_OS_OSX
  NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
  NSString *typeID = GetTypeIdentifier(typeSuffix);

  if (bundleID == nil || typeID == nil)
  {
    return false;
  }

  #pragma clang diagnostic push
  #pragma clang diagnostic ignored "-Wdeprecated-declarations"
  CFStringRef handler = LSCopyDefaultRoleHandlerForContentType((__bridge CFStringRef)typeID, kLSRolesAll);
  #pragma clang diagnostic pop

  if (handler == NULL)
  {
    return false;
  }

  bool matches = [bundleID caseInsensitiveCompare:(__bridge NSString *)handler] == NSOrderedSame;

  CFRelease(handler);

  return matches;
#else
  return false;
#endif
}

void Apple_FileType_SetCallback(FileTypeCallback callback)
{
#if TARGET_OS_OSX
  [[FunkinFileTypeListener shared] install];

  fileTypeCallback = callback;

  if (callback == nullptr || pendingFiles == nil)
  {
    return;
  }

  NSArray<NSString *> *buffered = [pendingFiles copy];

  [pendingFiles removeAllObjects];

  for (NSString *path in buffered)
  {
    callback([path UTF8String]);
  }
#endif
}
