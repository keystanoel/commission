# CommissionFlow standalone VPS edition

This branch is the independent deployment track. The existing Base44 app and GitHub Pages prototype on main remain untouched.

Target architecture: Node.js 22 + Express API, PostgreSQL 16, Docker Compose, secure authentication and branch-scoped authorization, automated database backups, and Nginx/TLS at the VPS edge.

Base44 remains operational until all data is exported and reconciled, owner/manager/staff permissions pass, imports/calculations/reconciliation/statements/reports pass, and a database restore is demonstrated. No DNS changes or production cutover before owner approval.

The existing SQLite database contains 130 original commission source rows and 11 distinct calculation bands. It has no live branches, users, or transactions. Base44 records must be exported separately. The supplied schedule resolves to 1 Offload band, 4 Load Agent bands, 5 Agent same Level bands, and 1 Agent Self band. Do not force Agent same Level into two bands without business approval.

The VPS provider and credentials are not yet supplied, so this branch is prepared for deployment but has not been deployed to a server.