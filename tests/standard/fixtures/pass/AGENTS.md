# Finance Sentry

## What this is

ASP.NET Core 10 modular monolith + Angular 22 SPA. Spec-driven. See [VISION.md](VISION.md).

## Commands

```bash
cd backend && dotnet restore FinanceSentry.sln --locked-mode
dotnet test FinanceSentry.sln --no-build -c Release
```

## Where truth lives

- Money semantics: [CONTEXT.md](CONTEXT.md)
- Runbook: `docs/runbook.md`

## Held paths

- `backend/**/Migrations/` - a schema change waits for the owner's click.

## Smoke journeys

- Sign in through the identity provider, open the accounts page, and read the net worth headline.

## Gotchas

- The prod compose file requires every edge variable; an unset one fails the deploy at interpolation.
