# Power BI repository publication audit

The source package was approved for publication after final Desktop visual acceptance and a successful cache-free portability test.

## Approved publication files

| Include | Contents and role |
| --- | --- |
| `dashboard/pbip/Campaign.pbip` | Desktop project entry point. Resolves to the sibling report folder. |
| `dashboard/pbip/Campaign.Report/definition.pbir`, `definition/`, `StaticResources/` | Local model link, five pages, 98 visual containers, two indexed bookmarks, the base theme and the registered editorial theme. |
| `dashboard/pbip/Campaign.SemanticModel/definition.pbism` and `definition/` | Complete TMDL definition with 25 tables, 15 relationships, 174 measures and 30 expressions. `RepositoryPath` ships as `C:\ReplaceWithRepositoryRoot`. |
| `dashboard/measures/01_expected_totals.dax`, `02_filter_propagation.dax`, `03_scope_and_blank_zero.dax`, `measure_dependencies.csv` | The existing 200 DAX checks and the measure dependency inventory. |
| `.gitignore`, `README.md`, `dashboard/README.md`, this audit, `reports/power_bi_reporting_plan.md`, `reports/analytical_reflection_journal.md` | Local-file exclusions, project documentation, refresh and acceptance instructions, analytical scope and implementation history. |

The change set contains 151 new files and three modified files. All 17 CSV inputs are already tracked, and the historical SQL, CSVs and analytical outputs remain unchanged.

## Exclusions and integrity

- Keep the original PBIX, the partial nested export and the accepted Desktop working project and backups local. The repository copy contains 144 project files. It excludes `.pbi` state and caches, Fabric `.platform` metadata, diagram layout, saved editor tabs, and local build recipes with machine-specific paths.
- The report definition and theme resources match the accepted working files byte for byte. Model files match apart from the portable `RepositoryPath` declaration. The PBIP shortcut and PBIR model reference use short relative sibling paths.
- Static checks counted the objects, parsed the project JSON, resolved both pointers, and checked the tracked CSV allowlist. A targeted text scan checked for machine-specific paths and common credential markers in the publication set. The release copy contains model definitions and the approved report visuals as text.
- The source package is the reproducible GitHub deliverable. Review and stage only the paths in the table after approval. Keep cache files and each user's resolved `RepositoryPath` out of future changes.

## Acceptance and remaining checks

The [setup and acceptance guide](README.md) documents 200 passing DAX checks on the working model and final visual approval of all five pages. The isolated, cache-free Desktop copy refreshed successfully after configuring `RepositoryPath`. Dashboard figures displayed correctly, five `Stage1Checks` returned `True`, and Data Quality showed 784 passed and zero failed. The publication copy retains the placeholder.

A separately recorded full navigation, visual-interaction and retention bookmark pass remains outstanding. Keyboard, screen-reader and high-contrast accessibility tests also remain outstanding. [Microsoft PBIP and local-file guidance](https://learn.microsoft.com/en-us/power-bi/developer/projects/projects-overview)
