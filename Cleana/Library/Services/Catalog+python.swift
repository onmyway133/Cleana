import Foundation

nonisolated extension Catalog {
    static let python: [CleanTarget] = [
        CleanTarget(
            id: "python.projectCaches", category: .python,
            title: "Project Caches", subtitle: "__pycache__, pytest, mypy, ruff, tox and notebook checkpoints",
            symbol: .scroll,
            source: .projectArtifacts([
                ProjectRule(markers: ["*.py"], folders: ["__pycache__", ".mypy_cache", ".pytest_cache", ".ruff_cache", ".tox", ".nox", "__pypackages__"]),
                ProjectRule(markers: ["*.ipynb"], folders: [".ipynb_checkpoints"]),
                ProjectRule(markers: ["pixi.toml"], folders: [".pixi"]),
            ]),
            preselect: .staleAfter(days: 14)
        ),
        CleanTarget(
            id: "python.venvs", category: .python,
            title: "Virtual Environments", subtitle: "Project .venv folders, recreate them with your installer",
            symbol: .shippingboxFill,
            source: .projectArtifacts([
                ProjectRule(
                    markers: ["pyproject.toml", "requirements.txt", "setup.py", "Pipfile", "*.py"],
                    folders: [".venv", "venv", "env"],
                    requiredInside: ["pyvenv.cfg"]
                ),
            ]),
            preselect: .none
        ),
        CleanTarget(
            id: "python.pip", category: .python,
            title: "pip, uv and Poetry", subtitle: "Downloaded wheels and package caches",
            symbol: .archiveboxFill,
            source: .paths(["Library/Caches/pip", ".cache/uv", "Library/Caches/pypoetry/cache", "Library/Caches/pypoetry/artifacts", ".pyenv/cache"])
        ),
        CleanTarget(
            id: "python.conda", category: .python,
            title: "Conda Packages", subtitle: "Environments link to these, so cleaning can free less than shown",
            symbol: .cubeFill,
            source: .paths([".conda/pkgs", "miniconda3/pkgs", "anaconda3/pkgs", "miniforge3/pkgs", "mambaforge/pkgs"]),
            preselect: .none
        ),
    ]
}
