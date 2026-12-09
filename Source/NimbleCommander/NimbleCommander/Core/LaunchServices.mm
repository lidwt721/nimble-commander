// Copyright (C) 2013-2026 Michael Kazakov. Subject to GNU General Public License version 3.
#include "LaunchServices.h"
#include <sys/stat.h>
#include <VFS/VFS.h>
#include <Utility/StringExtras.h>
#include <Utility/PathManip.h>
#include <Base/UnorderedUtil.h>
#include <Cocoa/Cocoa.h>
#include <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <CoreServices/CoreServices.h>
#include <unordered_map>
#include <ankerl/unordered_dense.h>
#include <mutex>

namespace nc::core {

using namespace std::literals;

/**
 * If container is not empty and has only the equal elements - return it.
 * Otherwise, return _default
 */
template <class InputIterator, class UnaryPredicate, class T>
inline T all_equal_or_default(InputIterator _first, InputIterator _last, UnaryPredicate _pred, T &&_default)
{
    if( _first == _last )
        return std::forward<T>(_default);

    T &&val = _pred(*_first);
    _first++;

    while( _first != _last ) {
        if( _pred(*_first) != val )
            return std::forward<T>(_default);
        ++_first;
    }
    return std::move(val);
}

static std::string GetDefaultHandlerPathForNativeItem(std::string_view _path)
{
    std::string result;
    const auto cf_url = CFURLCreateFromFileSystemRepresentation(
        nullptr, reinterpret_cast<const UInt8 *>(_path.data()), static_cast<CFIndex>(_path.length()), false);
    if( cf_url != nullptr ) {
        NSURL *const ns_url = (__bridge_transfer NSURL *)cf_url;
        if( NSURL *const handler_url = [NSWorkspace.sharedWorkspace URLForApplicationToOpenURL:ns_url];
            handler_url != nil && handler_url.path != nil ) {
            result = handler_url.path.fileSystemRepresentation;
        }
    }
    return result;
}

static std::vector<std::string> GetHandlersPathsForNativeItem(std::string_view _path)
{
    std::vector<std::string> result;
    const auto cf_url = CFURLCreateFromFileSystemRepresentation(
        nullptr, reinterpret_cast<const UInt8 *>(_path.data()), static_cast<CFIndex>(_path.length()), false);
    if( cf_url != nullptr ) {
        NSURL *const ns_url = (__bridge_transfer NSURL *)cf_url;
        NSArray<NSURL *> *const apps = [NSWorkspace.sharedWorkspace URLsForApplicationsToOpenURL:ns_url];
        result.reserve(apps.count);
        for( NSURL *app_url in apps )
            if( app_url.path != nil )
                result.emplace_back(app_url.path.fileSystemRepresentation);
    }
    return result;
}

static std::string GetDefaultHandlerPathForUTI(const std::string &_uti)
{
    NSString *const uti = [NSString stringWithUTF8StdString:_uti];
    if( !uti )
        return {};

    UTType *const type = [UTType typeWithIdentifier:uti];
    if( !type )
        return {};

    NSURL *const app_url = [NSWorkspace.sharedWorkspace URLForApplicationToOpenContentType:type];
    if( app_url != nil && app_url.path != nil )
        return app_url.path.fileSystemRepresentation;
    return {};
}

static std::vector<std::string> GetHandlersPathsForUTI(const std::string &_uti)
{
    NSString *const uti = [NSString stringWithUTF8StdString:_uti];
    if( !uti )
        return {};

    UTType *const type = [UTType typeWithIdentifier:uti];
    if( !type )
        return {};

    NSArray<NSURL *> *const apps = [NSWorkspace.sharedWorkspace URLsForApplicationsToOpenContentType:type];
    std::vector<std::string> result;
    result.reserve(apps.count);
    for( NSURL *app_url in apps )
        if( app_url.path != nil )
            result.emplace_back(app_url.path.fileSystemRepresentation);

    return result;
}

LauchServicesHandlers::LauchServicesHandlers() = default;

LauchServicesHandlers::LauchServicesHandlers(const VFSListingItem &_item, const nc::utility::UTIDB &_uti_db)
{
    if( _item.Host()->IsNativeFS() ) {
        m_UTI = _item.HasExtension() ? _uti_db.UTIForExtension(_item.Extension()) : "public.data";
        const auto path = _item.Path();
        m_Paths = GetHandlersPathsForNativeItem(path);
        m_DefaultHandlerPath = GetDefaultHandlerPathForNativeItem(path);
    }
    else if( !_item.IsDir() && _item.HasExtension() ) {
        m_UTI = _uti_db.UTIForExtension(_item.Extension());
        m_Paths = GetHandlersPathsForUTI(m_UTI);
        m_DefaultHandlerPath = GetDefaultHandlerPathForUTI(m_UTI);
    }
}

LauchServicesHandlers::LauchServicesHandlers(std::string_view _item_path,
                                             VFSHost &_host,
                                             const nc::utility::UTIDB &_uti_db)
{
    const std::string_view extension = nc::utility::PathManip::Extension(_item_path);
    if( _host.IsNativeFS() ) {
        m_UTI = extension.empty() ? "public.data" : _uti_db.UTIForExtension(extension);
        m_Paths = GetHandlersPathsForNativeItem(_item_path);
        m_DefaultHandlerPath = GetDefaultHandlerPathForNativeItem(_item_path);
    }
    else if( !extension.empty() ) {
        m_UTI = _uti_db.UTIForExtension(extension);
        m_Paths = GetHandlersPathsForUTI(m_UTI);
        m_DefaultHandlerPath = GetDefaultHandlerPathForUTI(m_UTI);
    }
}

LauchServicesHandlers::LauchServicesHandlers(const std::vector<LauchServicesHandlers> &_handlers_to_merge)
{
    // empty handler path means that there's no default handler available
    const auto default_handler = all_equal_or_default(
        begin(_handlers_to_merge), end(_handlers_to_merge), [](auto &i) { return i.m_DefaultHandlerPath; }, ""s);

    m_UTI =
        all_equal_or_default(begin(_handlers_to_merge), end(_handlers_to_merge), [](auto &i) { return i.m_UTI; }, ""s);

    // maps handler path to usage amount
    // then use only handlers with usage amount == _input.size() (or common ones)
    ankerl::unordered_dense::map<std::string, int> handlers_count;
    ankerl::unordered_dense::set<std::string_view, nc::UnorderedStringHashEqual, nc::UnorderedStringHashEqual> inserted;
    for( auto &i : _handlers_to_merge ) {
        // a very inefficient approach, should be rewritten if will cause lags on UI
        for( auto &p : i.m_Paths ) {
            // here we exclude multiple counting for repeating handlers for one content type
            if( !inserted.contains(p) ) {
                handlers_count[p]++;
                inserted.insert(p);
            }
        }
        inserted.clear();
    }

    for( const auto &i : handlers_count )
        if( i.second == static_cast<int>(_handlers_to_merge.size()) ) {
            m_Paths.emplace_back(i.first);
            if( i.first == default_handler )
                m_DefaultHandlerPath = default_handler;
        }
}

const std::vector<std::string> &LauchServicesHandlers::HandlersPaths() const noexcept
{
    return m_Paths;
}

const std::string &LauchServicesHandlers::DefaultHandlerPath() const noexcept
{
    return m_DefaultHandlerPath;
}

const std::string &LauchServicesHandlers::CommonUTI() const noexcept
{
    return m_UTI;
}

struct CachedLaunchServiceHandler {
    std::string path;
    time_t mtime;
    NSString *name;
    NSImage *icon;
    NSString *version;
    NSString *identifier;

    static CachedLaunchServiceHandler GetLaunchHandlerInfo(const std::string &_handler_path)
    {
        const std::lock_guard<std::mutex> lock{g_HandlersByPathLock};
        if( const auto i = g_HandlersByPath.find(_handler_path);
            i != end(g_HandlersByPath) && !IsOutdated(i->second.path, i->second.mtime) ) {
            return i->second;
        }
        else {
            auto h = BuildLaunchHandler(_handler_path);
            g_HandlersByPath[_handler_path] = h;
            return h;
        }
    }

private:
    static CachedLaunchServiceHandler BuildLaunchHandler(const std::string &_handler_path)
    {
        NSString *const path = [NSString stringWithUTF8StdString:_handler_path];
        if( !path )
            throw std::domain_error("malformed path");

        NSBundle *const handler_bundle = [NSBundle bundleWithPath:path];
        if( handler_bundle == nil )
            throw std::domain_error("can't open NSBundle");

        struct stat st;
        if( stat(_handler_path.c_str(), &st) != 0 )
            throw std::domain_error("stat() failed");

        CachedLaunchServiceHandler h;
        h.path = _handler_path;
        h.name = [NSFileManager.defaultManager displayNameAtPath:path];
        h.icon = CropHiResRepresentations([NSWorkspace.sharedWorkspace iconForFile:path]);
        h.version = [handler_bundle.infoDictionary objectForKey:@"CFBundleVersion"];
        h.identifier = handler_bundle.bundleIdentifier;
        h.mtime = st.st_mtime;

        return h;
    }

    static bool IsOutdated(const std::string &_path, time_t _mtime)
    {
        struct stat st;
        if( stat(_path.c_str(), &st) != 0 )
            return true;
        return _mtime != st.st_mtime;
    }

    static NSImage *CropHiResRepresentations(NSImage *_image)
    {
        const auto representations = _image.representations;
        std::vector<NSImageRep *> to_remove;
        for( NSImageRep *representation in representations )
            if( representation.pixelsHigh > 32 && representation.pixelsWide > 32 )
                to_remove.emplace_back(representation);
        for( NSImageRep *const &representation : to_remove )
            [_image removeRepresentation:representation];
        return _image;
    }

    static std::unordered_map<std::string, CachedLaunchServiceHandler> g_HandlersByPath;
    static std::mutex g_HandlersByPathLock;
};

[[clang::no_destroy]] std::unordered_map<std::string, CachedLaunchServiceHandler>
    CachedLaunchServiceHandler::g_HandlersByPath;
[[clang::no_destroy]] std::mutex CachedLaunchServiceHandler::g_HandlersByPathLock;

LaunchServiceHandler::LaunchServiceHandler(const std::string &_handler_path)
{
    const auto handler = CachedLaunchServiceHandler::GetLaunchHandlerInfo(_handler_path);
    m_AppID = handler.identifier;
    m_AppVersion = handler.version;
    m_AppName = handler.name;
    m_AppIcon = handler.icon;
    m_Path = _handler_path;
}

const std::string &LaunchServiceHandler::Path() const noexcept
{
    return m_Path;
}

NSString *LaunchServiceHandler::Name() const noexcept
{
    return m_AppName;
}

NSImage *LaunchServiceHandler::Icon() const noexcept
{
    return m_AppIcon;
}

NSString *LaunchServiceHandler::Version() const noexcept
{
    return m_AppVersion;
}

NSString *LaunchServiceHandler::Identifier() const noexcept
{
    return m_AppID;
}

bool LaunchServiceHandler::SetAsDefaultHandlerForUTI(const std::string &_uti) const
{
    if( _uti.empty() )
        return false;

    NSString *const uti = [NSString stringWithUTF8StdString:_uti];
    if( !uti )
        return false;

    const OSStatus ret =
        LSSetDefaultRoleHandlerForContentType((__bridge CFStringRef)uti, kLSRolesAll, (__bridge CFStringRef)m_AppID);
    return ret == noErr;
}

namespace {

constexpr auto g_EnabledKey = "nc.integration.handleFolders";
constexpr auto g_PreviousKey = "nc.integration.folderHandler.previous";

// 2.1.48: LSSetDefaultRoleHandlerForContentType answers paramErr (-50) on current
// macOS even when handed back the handler it has just reported, so the switch goes
// through NSWorkspace's content-type API instead.
UTType *FolderType()
{
    static UTType *const type = [UTType typeWithIdentifier:@"public.folder"];
    return type;
}

NSString *BundleIDForAppAtURL(NSURL *_url)
{
    if( _url == nil )
        return nil;
    NSBundle *const bundle = [NSBundle bundleWithURL:_url];
    return bundle.bundleIdentifier;
}

NSString *CurrentFolderHandlerID()
{
    UTType *const type = FolderType();
    if( type == nil )
        return nil;
    return BundleIDForAppAtURL([NSWorkspace.sharedWorkspace URLForApplicationToOpenContentType:type]);
}

void RequestFolderHandler(NSURL *_app_url)
{
    UTType *const type = FolderType();
    if( _app_url == nil || type == nil )
        return;
    [NSWorkspace.sharedWorkspace setDefaultApplicationAtURL:_app_url
                                        toOpenContentType:type
                                         completionHandler:^(NSError *) {
                                             // The caller polls for the result instead.
                                         }];
}

// The workspace API is asynchronous, so poll until the change shows up. Only ever
// called off the main thread - this blocks for up to _timeout seconds.
int WaitForFolderHandler(NSString *_expected_id, NSTimeInterval _timeout)
{
    if( _expected_id.length == 0 )
        return kLSNotAnApplicationErr;
    const NSTimeInterval deadline = NSDate.date.timeIntervalSinceReferenceDate + _timeout;
    while( NSDate.date.timeIntervalSinceReferenceDate < deadline ) {
        if( [CurrentFolderHandlerID() isEqualToString:_expected_id] )
            return noErr;
        [NSThread sleepForTimeInterval:0.02];
    }
    return kLSNotAnApplicationErr;
}

NSURL *AppURLForBundleID(NSString *_bundle_id)
{
    if( _bundle_id.length == 0 )
        return nil;
    return [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:_bundle_id];
}

} // namespace

bool FolderHandler::IsEnabled()
{
    return [NSUserDefaults.standardUserDefaults boolForKey:@(g_EnabledKey)];
}

int FolderHandler::Enable()
{
    NSString *const self_id = NSBundle.mainBundle.bundleIdentifier;
    if( self_id.length == 0 )
        return kLSNotAnApplicationErr;

    NSString *const current = CurrentFolderHandlerID();
    if( [current isEqualToString:self_id] ) {
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@(g_EnabledKey)];
        return noErr;
    }

    RequestFolderHandler(NSBundle.mainBundle.bundleURL);
    const int status = WaitForFolderHandler(self_id, 3.0);
    if( status != noErr )
        return status;

    NSUserDefaults *const defaults = NSUserDefaults.standardUserDefaults;
    // Remember what was there before, so the switch can put it back. Never record
    // ourselves - that would make "off" a no-op. Only written once the switch took
    // effect.
    [defaults setObject:( current.length ? current : @"com.apple.finder" ) forKey:@(g_PreviousKey)];
    [defaults setBool:YES forKey:@(g_EnabledKey)];
    return noErr;
}

int FolderHandler::Disable()
{
    NSUserDefaults *const defaults = NSUserDefaults.standardUserDefaults;
    NSString *target_id = [defaults stringForKey:@(g_PreviousKey)];
    if( target_id.length == 0 )
        target_id = @"com.apple.finder";

    NSURL *app_url = AppURLForBundleID(target_id);
    if( app_url == nil ) {
        target_id = @"com.apple.finder";
        app_url = AppURLForBundleID(target_id);
    }
    if( app_url == nil )
        return kLSNotAnApplicationErr;

    RequestFolderHandler(app_url);
    const int status = WaitForFolderHandler(target_id, 3.0);
    if( status != noErr )
        return status;

    [defaults removeObjectForKey:@(g_PreviousKey)];
    [defaults setBool:NO forKey:@(g_EnabledKey)];
    return noErr;
}

void FolderHandler::ApplyStoredPreference()
{
    NSUserDefaults *const defaults = NSUserDefaults.standardUserDefaults;

    if( !IsEnabled() ) {
        // 2.1.45 wrote "previous" *before* asking Launch Services, so a failed toggle
        // left a stale value behind - drop it, or the next "off" would be a no-op.
        if( [defaults stringForKey:@(g_PreviousKey)] )
            [defaults removeObjectForKey:@(g_PreviousKey)];
        return;
    }

    NSString *const self_id = NSBundle.mainBundle.bundleIdentifier;
    if( self_id.length == 0 )
        return;

    if( ![CurrentFolderHandlerID() isEqualToString:self_id] )
        RequestFolderHandler(NSBundle.mainBundle.bundleURL); // another app stole it
}

} // namespace nc::core
