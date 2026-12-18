# Finance Sentry
A personal finance aggregation platform (ASP.NET Core modular monolith plus Angular SPA): it syncs bank, crypto and brokerage accounts, computes money figures deterministically, and feeds a companion advisor agent over MCP. The glossary covers the money-semantics vocabulary and the research/discovery vocabulary (thesis, candidate, verdict, universe) a contributor meets in `docs/` and `backend/src/`.

## Language

**Module**:
One bounded slice of the modular monolith (`FinanceSentry.Modules.*`: BankSync, CryptoSync, BrokerageSync, Wealth, Research, Risk, Alerts, Companion, Radar, Events, ...), each with its own database schema and migrations run module by module.

**Provider**:
An external data source an account syncs from (TrueLayer, Monobank, Binance, Revolut X, Interactive Brokers, Inzhur), each behind an adapter. Providers listed in `ConnectionHealth:ActiveProviders` report a connection health state.

**Connection health**:
The provider-neutral state of one linked connection: `Healthy`, `Degraded`, `Failing`, `ActionRequired` or `Dormant`, driven by classified provider failures (`ConnectionHealthPolicy`, `ProviderFailure`).

**Sleeve**:
One kind of wealth source that makes up net worth: banking, brokerage or crypto (manual holdings are a fourth `IWealthSource`). Each is a registered `IWealthSource`; the three stored sleeve columns are frozen history, not extended.
