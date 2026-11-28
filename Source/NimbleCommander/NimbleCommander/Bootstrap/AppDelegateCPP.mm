// Copyright (C) 2016-2024 Michael Kazakov. Subject to GNU General Public License version 3.
#include "AppDelegateCPP.h"
#include <Utility/PathManip.h>
#include <Utility/StringExtras.h>
#include "AppDelegate.h"
#include <fmt/format.h>
#include <fstream>

namespace nc {

const std::filesystem::path &AppDelegate::ConfigDirectory()
{
    return NCAppDelegate.me.configDirectory;
}

const std::filesystem::path &AppDelegate::StateDirectory()
{
    return NCAppDelegate.me.stateDirectory;
}

const std::filesystem::path &AppDelegate::SupportDirectory()
{
    [[clang::no_destroy]] static const std::filesystem::path support_dir = [] {
        // Build the path to the support directory
        NSString *const executableName = [NSBundle.mainBundle.infoDictionary objectForKey:@"CFBundleExecutable"];
        NSArray *const paths =
            NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, true);
        if( paths.count == 0 ) {
            fmt::println(stderr, "Unable to locate the Application Support directory");
            exit(-1);
        }
        NSString *const ns_path = [paths objectAtIndex:0];
        const std::filesystem::path support_root = std::filesystem::path(ns_path.fileSystemRepresentation);
        const std::filesystem::path path =
            support_root / std::filesystem::path(executableName.fileSystemRepresentation);

        // lidw: the product used to be called "Nimble Commander-Fork". The support
        // directory is derived from the executable name, so carry the existing
        // config, state and language packs over instead of starting from an empty
        // one. A marker file records that this was done: LanguagePack::PacksDirectory
        // derives the same path from CFBundleExecutable and can create an empty
        // shell (with a freshly written default config) before this code runs.
        {
            const std::filesystem::path legacy = support_root / "Nimble Commander-Fork";
            const std::filesystem::path marker = path / ".lidw-migrated-from-fork";
            std::error_code ec;
            const bool already_done = std::filesystem::exists(marker, ec);
            if( legacy != path && std::filesystem::exists(legacy, ec) && !already_done ) {
                // Whatever sits at the destination already (an empty shell or a fresh
                // default config) is kept aside rather than merged, so the migrated
                // settings win and nothing gets lost.
                if( std::filesystem::exists(path, ec) ) {
                    std::filesystem::path backup = support_root / "Nimble Commander-wl.before-migration";
                    for( int i = 2; std::filesystem::exists(backup, ec); ++i )
                        backup = support_root / fmt::format("Nimble Commander-wl.before-migration-{}", i);
                    std::error_code backup_ec;
                    std::filesystem::rename(path, backup, backup_ec);
                    if( backup_ec ) {
                        std::filesystem::copy(path,
                                              backup,
                                              std::filesystem::copy_options::recursive |
                                                  std::filesystem::copy_options::copy_symlinks,
                                              backup_ec);
                    }
                }
                std::filesystem::rename(legacy, path, ec);
                if( ec ) {
                    ec.clear();
                    std::filesystem::copy(legacy,
                                          path,
                                          std::filesystem::copy_options::recursive |
                                              std::filesystem::copy_options::copy_symlinks,
                                          ec);
                }
                if( !ec ) {
                    if( std::ofstream marker_out(marker); marker_out )
                        marker_out << "migrated from \"Nimble Commander-Fork\"\n";
                }
            }
        }

        // Create it if it's not there
        std::filesystem::create_directories(path);

        return EnsureTrailingSlash(path);
    }();
    return support_dir;
}

const std::shared_ptr<nc::panel::NetworkConnectionsManager> &AppDelegate::NetworkConnectionsManager()
{
    return NCAppDelegate.me.networkConnectionsManager;
}

} // namespace nc
