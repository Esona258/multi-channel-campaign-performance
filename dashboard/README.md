# Power BI report setup and acceptance

The [editable Power BI project](pbip/Campaign.pbip) contains the five-page report and its Import-mode semantic model. The report uses enhanced PBIR, the model uses TMDL, and both resolve through relative project links. The model contains **25 tables, 15 relationships, 174 measures and 30 expressions**. The frozen historical cohort, attribution and denominator rules are documented in the [approved reporting plan](../reports/power_bi_reporting_plan.md).

## Open and refresh a fresh checkout

1. Clone or extract the complete repository into a short local Windows path outside synchronised storage. Use a current Power BI Desktop release that supports enhanced PBIR and TMDL. Keep the project entry point and both sibling folders together. [Microsoft PBIP project requirements](https://learn.microsoft.com/en-us/power-bi/developer/projects/projects-overview)
2. Open `dashboard/pbip/Campaign.pbip` in Power BI Desktop. The project ships without cached data. [Microsoft semantic model cache behaviour](https://learn.microsoft.com/en-us/power-bi/developer/projects/projects-dataset#cacheabf)
3. Open **Transform data → Manage Parameters**. Set the required Text parameter **RepositoryPath** to the absolute path of the checkout root, the folder that directly contains `data`, `dashboard` and `reports`. The checked-in placeholder is `C:\ReplaceWithRepositoryRoot`. Use your own checkout path for the local session.
4. Select **Close & Apply**. If the tables have not loaded, select **Home → Refresh**. The model reads 17 tracked CSVs under `data/analysis` and `data/profiling`. Resolve any local file access or privacy prompts according to your environment. The source is the local CSV set and requires no BigQuery or Fabric connection.
5. In Data view, expect five `True` rows in `Stage1Checks`. In DAX Query View, run [expected totals](measures/01_expected_totals.dax), [filter propagation](measures/02_filter_propagation.dax) and [scope, blank and zero](measures/03_scope_and_blank_zero.dax). Expect 157, 21 and 22 passing rows, respectively. If you save the refreshed project locally, restore the placeholder before proposing changes to the versioned expressions file.

## Verification record

| Check | Evidence |
| --- | --- |
| Stage 1 Desktop | Apply created 25 tables and refresh completed. Five `Stage1Checks` rows returned `True`. |
| Stage 2 Desktop | All 15 expected relationships were visible with single-direction arrows. All 25 tables were retained. |
| Stage 3 Desktop | All 174 measures applied in dependency order. All 200 DAX Query View checks passed, including 21 filter propagation and isolation cases. |
| Recovered working project | Desktop opened the reconstructed project and loaded the model. The Executive pilot rendered and the displayed rates and USD matched the expected results. All five pages subsequently opened and rendered. The final visual acceptance passed and all five pages were approved. |
| Repository copy | Static verification matched the model inventory, resolved project pointers, found all 17 tracked CSV inputs, and confirmed that the copied report definition and theme resources match the accepted files. The checked-in parameter uses a placeholder. |
| Isolated cache-free Desktop copy | Refresh succeeded after setting `RepositoryPath`. Dashboard figures displayed correctly, all five `Stage1Checks` rows returned `True`, and Data Quality displayed 784 passed and zero failed. |

A separately recorded exhaustive visual-interaction and bookmark pass remains outstanding. It should cover navigation, date and cohort isolation, both retention bookmark states, and audit drill-down. Keyboard, screen-reader and high-contrast accessibility checks also remain outstanding. The 200 DAX checks were confirmed on the working model.
