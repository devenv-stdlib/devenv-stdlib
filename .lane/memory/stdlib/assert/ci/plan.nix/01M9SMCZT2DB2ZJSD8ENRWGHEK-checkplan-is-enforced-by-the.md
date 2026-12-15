---
id: 01M9SMCZT2DB2ZJSD8ENRWGHEK
anchor: '@file'
created: 2026-12-14T06:38:49Z
norm: '1'
sig: 769bfdc6ab71a9a2
body_hash: 10649ab05354b950
raw_hash: d94e9f262e45a36a
lines: 1-121
---

checkPlan is enforced by the language-matrix preset, not by github_actions.render: render unit tests use custom runner profiles that are not runner catalog entries, so a render-time catalog assert would reject legitimate fixtures.
