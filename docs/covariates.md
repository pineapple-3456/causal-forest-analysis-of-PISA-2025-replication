# PISA 2025: Analysis Covariate Dictionary

Source: the PISA 2025 codebook (`PISA2025_CODEBOOK.xlsx`), available from the OECD PISA 2025 Database. `HOMEPOS`, `HISEI`, `PAREDINT`, `ST004D01T`, `AGE`, `GRADE`, `FAMSUP`, `REPEAT`, `TEACHSUP`, `FEELSAFE`, and `BULLIED` come from the student data file (`CY09_MS_STU_PUF.sav`); the remaining variables come from the school data file (`CY09_MS_SCH_PUF.sav`). WLE denotes a weighted likelihood estimate index derived from item response theory.

| Analysis label | PISA field | Description |
|---|---|---|
| Home possessions | `HOMEPOS` | Home possessions index (WLE), summarizing the learning, cultural, and material resources available in the student's home. |
| Parental occupational status | `HISEI` | International Socio-Economic Index (ISEI) of occupational status for the higher-status parent. |
| Parental education in years | `PAREDINT` | Years of education of the more educated parent, measured as years of completed education. |
| Student gender | `ST004D01T` | Student gender in the public-use data: 1 = female, 2 = male. |
| Student age | `AGE` | Student age in years. |
| Grade | `GRADE` | Student's grade relative to the modal grade of 15-year-olds in the country or economy; 0 = modal grade, negative values = below the modal grade, positive values = above the modal grade. |
| Students' perceived family support | `FAMSUP` | Students' perceived family support index (WLE). |
| Grade repetition | `REPEAT` | Whether the student has repeated a grade. |
| Science teacher support | `TEACHSUP` | Students' perceived science teacher support index (WLE). |
| Feeling safe at school | `FEELSAFE` | Students' feeling of safety at school index (WLE). |
| Students' experience of bullying | `BULLIED` | Students' experience of bullying index (WLE). |
| School support for disadvantaged students | `SC428Q06DA` | Principal report of how often most school staff provided extra support to students from disadvantaged backgrounds during the previous school year. |
| Shortage of school materials | `EDUSHORT` | School shortage of educational materials index (WLE). |
| Shortage of school staff | `STAFFSHORT` | School shortage of educational staff index (WLE). |
| Negative school climate | `NEGSCLIM` | Principal-reported negative school climate index (WLE), summarizing student behavior problems in the school. |
| Homework help from school staff | `SC212Q02JA` | Whether the school provides staff to help students with homework. |
| Extra science lessons at school | `SC401Q01DA` | Whether the school provides science lessons outside regular lesson time. |
| Science teacher training | `SCTRAIN` | School science teacher training index (WLE). |
| School leadership | `EDULEAD` | Principal educational leadership practices index (WLE). |
| Student choice in science studies | `FREESCIE` | Students' freedom to choose science courses index (WLE). |
| School extracurricular activities | `ALLACTIV` | School extracurricular activities index (WLE). |

## Coding and transformations

Gender is coded 0 for female and 1 for male. Grade repetition is coded 0 for never repeated and 1 for repeated at least once. Homework help from school staff and extra science lessons at school are coded 0 when not available and 1 when available. The other 17 continuous or ordinal variables are centered within each country or economy. Student-level country means use the final student weight `W_FSTUWT`; school-level country means use an equal-weight average across distinct schools. Missing values are retained and handled by the missingness-incorporated-in-attributes (MIA) splitting in `grf`.

For the best linear projection (BLP), the 17 centered continuous or ordinal variables are further divided by their weighted standard deviation in the full analytic sample; binary variables remain on their 0/1 scale. BLP coefficients for continuous or ordinal variables therefore represent the change in CATE per one weighted standard deviation, and binary coefficients represent the difference relative to the reference category (0).
