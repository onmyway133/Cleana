import Foundation

nonisolated extension Catalog {
    static let jvm: [CleanTarget] = [
        CleanTarget(
            id: "jvm.projectBuilds", category: .java,
            title: "Project Build Folders", subtitle: "Gradle build, Maven and sbt target in projects",
            symbol: .folderFill,
            source: .projectArtifacts([
                ProjectRule(markers: ["build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts"], folders: ["build", ".gradle"]),
                ProjectRule(markers: ["pom.xml"], folders: ["target"]),
                ProjectRule(markers: ["build.sbt"], folders: ["target", "project/target"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "jvm.gradle", category: .java,
            title: "Gradle Caches", subtitle: "Dependencies, build cache and daemon logs",
            symbol: .gearshape2Fill,
            source: .paths([".gradle/caches", ".gradle/daemon"])
        ),
        CleanTarget(
            id: "jvm.gradleWrapper", category: .java,
            title: "Gradle Distributions", subtitle: "Wrapper downloads not used for 60 days",
            symbol: .archiveboxFill,
            source: .contents([".gradle/wrapper/dists"]),
            preselect: .staleAfter(days: 60)
        ),
        CleanTarget(
            id: "jvm.android", category: .android,
            title: "Android Caches", subtitle: "SDK and build caches, Android Studio caches",
            symbol: .cpuFill,
            source: .paths([".android/cache", ".android/build-cache", "Library/Caches/Google/AndroidStudio*"])
        ),
        CleanTarget(
            id: "jvm.ivy", category: .java,
            title: "Ivy and sbt", subtitle: "Scala build tool downloads, slow to fetch again",
            symbol: .cubeFill,
            source: .paths([".ivy2/cache", ".sbt/boot"]),
            preselect: .none
        ),
        CleanTarget(
            id: "jvm.maven", category: .java,
            title: "Maven Repository", subtitle: "Every downloaded artifact, including ones you installed locally",
            symbol: .shippingboxFill,
            source: .contents([".m2/repository"]),
            preselect: .none
        ),
    ]
}
