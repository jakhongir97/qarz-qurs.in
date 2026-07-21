# Borrow Request Flow

Assumption: `A` is the borrower and `B` is the lender.

After successful disbursement, the obligation must be:

- `A owes B`

The obligation must be created only after money delivery is confirmed.

## Main Flow

```mermaid
flowchart LR
    A1["A creates borrow request"] --> A2["Request status: pending"]
    A2 --> A3{"B decision"}
    A3 -->|"Reject"| A4["Request status: rejected"]
    A3 -->|"Accept"| A5["B passes MyID step-up if required"]
    A5 --> A6["Request status: approved_awaiting_disbursement"]
    A6 --> A7{"Disbursement method"}
    A7 -->|"Cash"| C1["Cash handover flow starts"]
    A7 -->|"Online transfer"| O1["Open provider or bank flow"]

    C1 --> C2["B marks cash handed over"]
    C2 --> C3["A confirms receipt"]
    C3 --> C4["Optional MyID step-up for A on high-risk cash cases"]
    C4 --> OBL["Create obligation: A owes B"]

    O1 --> O2["User completes provider flow"]
    O2 --> O3{"Provider webhook says success"}
    O3 -->|"No"| F1["Request status: failed_retryable"]
    O3 -->|"Yes"| OBL

    OBL --> S1["Request status: funded"]
    S1 --> S2["Obligation status: active"]
    S2 --> S3["Repayment happens later"]
    S3 --> S4["Obligation status: settled"]
```

## Cash Sequence

```mermaid
sequenceDiagram
    participant A as Borrower A
    participant B as Lender B
    participant App as Qarz Qurs
    participant MyID as MyID

    A->>App: Create request
    App-->>B: Notify about request
    B->>App: Accept request
    App->>MyID: Verify B for acceptance if needed
    MyID-->>App: B verified
    B->>App: Choose cash
    B-->>A: Hand over cash
    A->>App: Confirm receipt
    App->>MyID: Verify A on receipt if high-risk
    MyID-->>App: A verified
    App->>App: Create obligation "A owes B"
    App-->>A: Show funded request
    App-->>B: Show active receivable
```

## Online Transfer Sequence

```mermaid
sequenceDiagram
    participant A as Borrower A
    participant B as Lender B
    participant App as Qarz Qurs
    participant MyID as MyID
    participant PSP as Bank or Payment Provider

    A->>App: Create request
    App-->>B: Notify about request
    B->>App: Accept request
    App->>MyID: Verify B for acceptance if needed
    MyID-->>App: B verified
    B->>App: Choose online transfer
    App->>PSP: Create payment or transfer intent
    App-->>B: Open provider flow
    B->>PSP: Complete transfer

    alt Transfer success
        PSP-->>App: Webhook success
        App->>App: Create obligation "A owes B"
        App-->>A: Request funded
        App-->>B: Receivable active
    else Transfer failed or cancelled
        PSP-->>App: Webhook failed
        App-->>B: Show retry
        App-->>A: Request still not funded
    end
```

Cash handover exception handling:
- Before lender marks cash handed over, lender can cancel the disbursement attempt and retry later.
- After lender marks cash handed over, borrower can either confirm receipt or dispute receipt.
- Stale unconfirmed handovers are moved to disputed by `php artisan borrow-requests:expire-stale-cash-handovers`.
- No repayment obligation is created until borrower receipt confirmation or a future manual resolution confirms receipt.

## Proof and Legalization

- `MyID` proves who accepted or confirmed the action.
- `MyID` does not by itself prove that money moved.
- For `cash`, proof should be:
  - `B` confirms handover
  - `A` confirms receipt
  - optional MyID step-up for one or both sides on risky cases
- For `online transfer`, proof should be:
  - provider transaction id
  - provider webhook or server-side confirmation

## MyID Storage Recommendation

Store MyID references and verification metadata, not client photos by default.

Recommended fields:

- `myid_session_id`
- `verification_purpose`
- `result_code`
- `comparison_value`
- `verified_at`
- `consent_at`
- `user_id`
- `request_id` or related entity id

Avoid storing selfie or face image unless there is a clear legal and compliance requirement.

## Important Rules

- Accepting a request does not create the obligation yet.
- Successful disbursement creates the obligation.
- If disbursement fails, the user must be able to retry.
- Mobile return from bank app is not final proof.
- Provider webhook or server-side confirmation must be the source of truth for online transfer success.
