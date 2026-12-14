# Quality gate

## Blockers

- Build or link failure.
- Functional regression, data loss, or a broken migration.
- Security or privacy regression, including a weakened evidence, permission,
  TLS, token, or sharing check.
- An approved Figma screen changed without approval.
- A control that cannot be used, or a layout that is broken at 375/393/440.
- Debug-only UI reachable in Release.
- A false success, placeholder account, or invented data.

## Warnings

- Decorative gradient, glow, shadow, badge, or icon.
- Card nesting, repeated card template, or a section with no task.
- Redundant heading + explanation.
- Fixed width or height that should fill, hug, or measure.
- Visual inconsistency in type, spacing, or ink.
- An anti-slop hit that needs a judgment.

## Review required

- Brand artwork, wordmark, logo, icon, or palette change.
- Tab order, navigation model, or information architecture change.
- A Figma-approved composition change.
- A new external service, capability, or paid call.
- Deleting stored data, or changing a privacy boundary.

## Commands

```bash
bash tools/checks/run-native-polish-checks.sh
bash tools/checks/run-anti-slop-checks.sh
bash tools/checks/run-ui-copy-checks.sh
bash tools/checks/run-responsive-layout-checks.sh
bash tools/checks/run-generation-quality-checks.sh
bash tools/checks/run-next-generation-checks.sh
```

The full regression runner includes the design checks. A warning is allowed
only when the review records why; a blocker stops the commit.

## Reporting

Statuses are `Not Started`, `In Progress`, `Implemented`, `Verified`,
`Blocked`, `Not Run`. Implemented means the code exists. Verified means the
specific check ran and passed on the named surface. Compilation is not visual
verification. A simulator pass is not a device pass. A static text check is not
a model-quality pass.
