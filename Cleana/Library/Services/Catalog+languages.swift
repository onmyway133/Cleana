import Foundation

nonisolated extension Catalog {
    static let languages: [CleanTarget] = [
        CleanTarget(
            id: "lang.flutter", category: .flutter,
            title: "Flutter and Dart", subtitle: "build and .dart_tool in Flutter projects",
            symbol: .wind,
            source: .projectArtifacts([
                ProjectRule(markers: ["pubspec.yaml"], folders: ["build", ".dart_tool", "linux/flutter/ephemeral", "windows/flutter/ephemeral"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.dotnet", category: .dotnet,
            title: ".NET", subtitle: "bin and obj next to C# and F# projects",
            symbol: .curlybraces,
            source: .projectArtifacts([
                ProjectRule(markers: ["*.csproj", "*.fsproj"], folders: ["obj"]),
                // Only build output: a bin folder holding Debug or Release, not one with checked-in scripts.
                ProjectRule(markers: ["*.csproj", "*.fsproj"], folders: ["bin"], requiredInside: ["Debug", "Release"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.php", category: .php,
            title: "Composer vendor", subtitle: "vendor folders in PHP projects",
            symbol: .chevronLeftForwardslashChevronRight,
            source: .projectArtifacts([ProjectRule(markers: ["composer.json"], folders: ["vendor"])]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.otherProjects", category: .buildTools,
            title: "Other Build Folders", subtitle: "Elixir, Haskell, Zig, CMake and Terraform output in projects",
            symbol: .hammerFill,
            source: .projectArtifacts([
                ProjectRule(markers: ["mix.exs"], folders: ["_build", ".elixir-tools", ".elixir_ls", ".lexical"]),
                ProjectRule(markers: ["stack.yaml"], folders: [".stack-work"]),
                ProjectRule(markers: ["cabal.project"], folders: ["dist-newstyle"]),
                ProjectRule(markers: ["build.zig"], folders: ["zig-cache", ".zig-cache", "zig-out"]),
                ProjectRule(markers: ["CMakeLists.txt"], folders: ["build", "cmake-build-debug", "cmake-build-release"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.terraform", category: .buildTools,
            title: "Terraform Folders", subtitle: "Providers and modules, can also hold backend settings, check first",
            symbol: .serverRack,
            source: .projectArtifacts([
                ProjectRule(markers: [".terraform.lock.hcl"], folders: [".terraform"]),
                ProjectRule(markers: ["terragrunt.hcl"], folders: [".terragrunt-cache"]),
            ]),
            preselect: .none
        ),
        CleanTarget(
            id: "lang.gameEngines", category: .gameEngines,
            title: "Game Engine Caches", subtitle: "Unity Library, Unreal and Godot caches, slow to rebuild",
            symbol: .gamecontrollerFill,
            source: .projectArtifacts([
                ProjectRule(markers: ["Assembly-CSharp.csproj"], folders: ["Library", "Temp", "Obj", "Logs", "MemoryCaptures"]),
                ProjectRule(markers: ["*.uproject"], folders: ["Binaries", "DerivedDataCache", "Intermediate"]),
                ProjectRule(markers: ["project.godot"], folders: [".godot"]),
            ]),
            preselect: .none
        ),
        CleanTarget(
            id: "lang.rubyCaches", category: .ruby,
            title: "Ruby Caches", subtitle: "Bundler, rbenv and gem spec downloads",
            symbol: .archiveboxFill,
            source: .paths([".bundle/cache", ".rbenv/cache", ".gem/specs"])
        ),
        CleanTarget(
            id: "lang.composerCache", category: .php,
            title: "Composer Cache", subtitle: "Downloaded packages",
            symbol: .archiveboxFill,
            source: .paths([".composer/cache", "Library/Caches/composer"])
        ),
        CleanTarget(
            id: "lang.buildCaches", category: .buildTools,
            title: "Package Caches", subtitle: "Hex and Zig downloads",
            symbol: .archiveboxFill,
            source: .paths([".hex/cache", ".cache/zig"])
        ),
        CleanTarget(
            id: "lang.cabal", category: .buildTools,
            title: "Cabal Packages", subtitle: "Haskell packages, the next build downloads and rebuilds them all",
            symbol: .archiveboxFill,
            source: .paths([".cabal/packages"]),
            preselect: .none
        ),
        CleanTarget(
            id: "lang.nuget", category: .dotnet,
            title: "NuGet Packages", subtitle: "Every project restores them again",
            symbol: .shippingboxFill,
            source: .paths([".nuget/packages"]),
            preselect: .none
        ),
        CleanTarget(
            id: "lang.pub", category: .flutter,
            title: "Pub Cache", subtitle: "Dart packages, every project downloads them again. Global tools are kept",
            symbol: .shippingboxFill,
            source: .paths([".pub-cache/hosted", ".pub-cache/git"]),
            preselect: .none
        ),
    ]
}
