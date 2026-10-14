import Foundation

nonisolated extension Catalog {
    static let languages: [CleanTarget] = [
        CleanTarget(
            id: "lang.flutter", category: .languages,
            title: "Flutter and Dart", subtitle: "build and .dart_tool in Flutter projects",
            symbol: .wind,
            source: .projectArtifacts([
                ProjectRule(markers: ["pubspec.yaml"], folders: ["build", ".dart_tool", "linux/flutter/ephemeral", "windows/flutter/ephemeral"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.dotnet", category: .languages,
            title: ".NET", subtitle: "bin and obj next to C# and F# projects",
            symbol: .curlybraces,
            source: .projectArtifacts([ProjectRule(markers: ["*.csproj", "*.fsproj"], folders: ["bin", "obj"])]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.php", category: .languages,
            title: "PHP Composer", subtitle: "vendor folders in projects and the Composer cache",
            symbol: .chevronLeftForwardslashChevronRight,
            source: .projectArtifacts([ProjectRule(markers: ["composer.json"], folders: ["vendor"])]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.otherProjects", category: .languages,
            title: "Other Build Folders", subtitle: "Elixir, Haskell, Zig, CMake and Terraform output in projects",
            symbol: .hammerFill,
            source: .projectArtifacts([
                ProjectRule(markers: ["mix.exs"], folders: ["_build", ".elixir-tools", ".elixir_ls", ".lexical"]),
                ProjectRule(markers: ["stack.yaml"], folders: [".stack-work"]),
                ProjectRule(markers: ["cabal.project"], folders: ["dist-newstyle"]),
                ProjectRule(markers: ["build.zig"], folders: ["zig-cache", ".zig-cache", "zig-out"]),
                ProjectRule(markers: ["CMakeLists.txt"], folders: ["build", "cmake-build-debug", "cmake-build-release"]),
                ProjectRule(markers: [".terraform.lock.hcl"], folders: [".terraform"]),
                ProjectRule(markers: ["terragrunt.hcl"], folders: [".terragrunt-cache"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "lang.gameEngines", category: .languages,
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
            id: "lang.caches", category: .languages,
            title: "Package Caches", subtitle: "Bundler, rbenv, Composer, Hex, Cabal and Zig downloads",
            symbol: .archiveboxFill,
            source: .paths([
                ".bundle/cache", ".rbenv/cache", ".gem/specs", ".composer/cache", "Library/Caches/composer",
                ".hex/cache", ".cabal/packages", ".cache/zig",
            ])
        ),
        CleanTarget(
            id: "lang.stores", category: .languages,
            title: "Package Stores", subtitle: "NuGet and pub packages, every project downloads them again",
            symbol: .shippingboxFill,
            source: .paths([".nuget/packages", ".pub-cache"]),
            preselect: .none
        ),
    ]
}
