# lifekit-hq/.github glossary

**Standard**:
The checklist in `REPO-STANDARD.md`. Each item has an id (F1, G3, K3) and a way it is held: check, health, setting or review.

**Item**:
One rule of the standard, named by its id. A waiver, a check failure and a fixture all name the item.

**Adopted standard**:
A public standard section 1 points to instead of restating, named by its A-id (A1 to A9), with our pick among its options.

**Check**:
An item the shared `standard.yml` fails a pull request on.

**Health**:
An item the shared `health.yml` judges on `main` and weekly, from what GitHub and Scorecard report: the community profile and the Scorecard score. Public repositories only.

**Waiver**:
An input to `standard.yml` or `health.yml` that excuses one item for one repository. It carries a reason and prints on every run.

**Version tag**:
The major tag (`v4`) callers pin the shared workflows to; each release also carries an exact tag (`v4.0.0`) that callers do not pin. An amendment to the standard raises it, and Dependabot proposes it.

**Kept repository**:
A repository the standard applies to. Frozen and archived repositories, mirrors and practice repositories are out of scope.
