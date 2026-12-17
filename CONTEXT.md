# lifekit-hq/.github glossary

**Standard**:
The checklist in `REPO-STANDARD.md`. Each item has an id (F1, G3, K3) and a way it is held: check, setting or review.

**Item**:
One rule of the standard, named by its id. A waiver, a check failure and a fixture all name the item.

**Check**:
An item the shared `standard.yml` fails a pull request on.

**Waiver**:
An input to `standard.yml` that excuses one item for one repository. It carries a reason and prints on every run.

**Version tag**:
The major tag (`v2`) callers pin the shared workflows to; each release also carries an exact tag (`v2.0.0`) that callers do not pin. An amendment to the standard raises it, and Dependabot proposes it.

**Kept repository**:
A repository the standard applies to. Frozen and archived repositories, mirrors and practice repositories are out of scope.
