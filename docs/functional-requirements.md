# FinUP — Mobile Loan App Functional Requirements

**Document type:** Product Requirements / Functional Specification  
**Version:** 1.0  
**Status:** Draft for product, UX, engineering, and operations review  
**Product name:** FinUP *(working title, renamed from SENDUP on 6 December 2026; code and target names stay `SENDUP`; trademark and domain clearance not confirmed)*  
**Platform:** iOS and Android  
**Primary market:** Mongolia  
**Primary language:** Mongolian (`mn-MN`)  
**Currency:** Mongolian tögrög (`MNT`, `₮`)  
**Product category:** Consumer digital lending application

---

## 1. Purpose

This document defines the functional requirements for a customer-facing mobile loan application. It describes what customers must be able to do, the system responses required for each action, the core business workflows, and the supporting integrations.

The application should support the full customer journey:

**Discover → Register → Verify identity → Check eligibility → Apply → Receive decision → Sign contract → Receive funds → Repay → Manage loan → Close loan**

The experience should be mobile-first, simple to understand, transparent about the cost of borrowing, and resilient to network or integration failures.

> **Important:** This is a product and system requirements draft, not legal advice or confirmation of regulatory compliance. Product rules, consent wording, fees, disclosures, identity checks, credit bureau access, electronic signature requirements, retention periods, and collections processes must be confirmed by the lender's legal, compliance, risk, and operations teams before release.

---

## 2. Product goals

1. Let eligible customers understand available loan products and estimated repayment obligations.
2. Allow customers to complete a loan application digitally with minimal repeated data entry.
3. Provide clear application status and explain when additional information is required.
4. Present the final approved offer, all material costs, and contract terms before acceptance.
5. Allow customers to receive funds into an eligible verified account.
6. Let customers view their outstanding balance, due dates, repayment history, and loan documents.
7. Support convenient repayment and provide reliable confirmation and receipts.
8. Provide secure self-service for profile, verification, consent, notifications, and support.
9. Reduce avoidable branch and call-center interactions through clear status, guidance, and self-service.
10. Integrate with the lender's loan management, payment, identity, credit information, notification, and analytics systems.

---

## 3. Scope

### 3.1 In scope

- App onboarding and authentication
- Customer profile and contact verification
- Identity verification and KYC workflow
- Consent capture and consent history
- Loan product catalogue
- Loan eligibility / pre-qualification display
- Loan calculator and repayment estimate
- Loan application creation and submission
- Required information and document collection
- Credit information and risk assessment workflow orchestration
- Application status tracking
- Offer presentation and acceptance
- Contract review and electronic signing integration
- Disbursement account selection and status
- Active loan dashboard and loan details
- Repayment schedule and payment
- Payment status, transaction history, receipts, and statements
- Additional repayment / early settlement request, where supported
- Loan extension or restructuring request, where supported
- Notifications and reminders
- Profile, security, and device settings
- Help, FAQ, contact, complaint, and support request
- Audit events, analytics events, and operational monitoring

### 3.2 Out of scope for the initial customer app

Unless explicitly included in a separate release, the following are not customer-app functions:

- Internal credit analyst workbench
- Loan officer application approval interface
- Collection agent workbench
- Full loan origination system (LOS)
- Core loan management system (LMS)
- General ledger and accounting
- Back-office reconciliation console
- Internal fraud investigation dashboard
- Manual risk model configuration
- Branch cash operations

The app may display the results of these back-office processes through APIs, but does not replace the internal systems.

---

## 4. Assumptions and product decisions to confirm

| ID | Assumption / open decision | Required owner |
|---|---|---|
| A-01 | FinUP is a working product name only | Product / Legal |
| A-02 | Initial release targets individual borrowers in Mongolia | Product |
| A-03 | Loan products, limits, rates, fees, terms, and eligibility are server-configured | Product / Risk |
| A-04 | The lender's backend is the source of truth for loan amounts, balances, rates, schedules, and statuses | Engineering |
| A-05 | The app supports MNT in the initial release | Product / Finance |
| A-06 | OTP is used for phone verification; stronger authentication is required for sensitive actions | Security |
| A-07 | KYC, credit bureau, income, bank account, and e-signature providers depend on contracted integrations | Operations / Legal / Engineering |
| A-08 | Repayment methods and payment providers are selected by the lender | Finance / Operations |
| A-09 | Some capabilities may be hidden or unavailable depending on product, customer, and loan status | Product / Risk |
| A-10 | Final loan approval is determined by the lender's authoritative decision service, not by the mobile app | Risk / Engineering |

---

## 5. User roles and permissions

| Role | Description | Main permissions |
|---|---|---|
| Guest | Not signed in | View public product information, FAQs, terms, contact information |
| Registered customer | Account created, identity may be incomplete | View profile, verify phone, begin KYC |
| Verified customer | Required identity checks completed | Check eligibility, apply for available products |
| Applicant | Has one or more applications | View application details, submit requested information, accept or decline an offer |
| Borrower | Has an active or historical loan | View loan, schedule, repay, download receipts and documents |
| Support user | Internal support role, outside the customer app | Access only through authorized internal support tools |
| Administrator | Internal privileged role | Not exposed as a customer-app role |

**Authorization rule:** The app must never grant access based solely on a client-side flag. Every protected operation must be authorized by the backend for the authenticated customer and relevant resource.

---

## 6. Main navigation and information architecture

The recommended primary navigation has five destinations:

1. **Нүүр** — financial overview and quick actions.
2. **Зээл** — products, applications, and active loans.
3. **Гүйлгээ** — repayments, disbursements, fees, and receipts.
4. **Мэдэгдэл** — application, loan, payment, and service notifications.
5. **Профайл** — identity, bank accounts, consent, security, and support.

Navigation items may be hidden or adapted according to the customer's state, but key account and loan information must remain discoverable.

---

# 7. Functional requirements

Priority definitions:

- **P0 — Release critical:** Required for a safe, usable first production release.
- **P1 — Important:** Strongly recommended for the first release or immediate follow-up.
- **P2 — Later:** Valuable enhancement, subject to product strategy and operational readiness.

## 7.1 App launch, onboarding, and public information

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-001 | P0 | App launch | The app shall show a branded launch screen and load the minimum configuration required to start. |
| FR-002 | P0 | Maintenance state | The app shall show a maintenance message when the backend indicates the service is unavailable. |
| FR-003 | P0 | Minimum version check | The app shall detect unsupported versions and prompt the customer to update. |
| FR-004 | P0 | Onboarding | First-time users shall be able to view a short explanation of the service and its main steps. |
| FR-005 | P0 | Skip onboarding | Returning customers shall be able to skip introductory slides. |
| FR-006 | P0 | Product catalogue access | Guests shall be able to view public loan product information that the lender permits to be public. |
| FR-007 | P0 | Public disclosures | The app shall provide access to applicable service terms, privacy notice, fee information, and contact details. |
| FR-008 | P1 | Deep links | The app shall open supported product, application, notification, and support destinations from approved deep links. |
| FR-009 | P1 | Language setting | The app shall support the configured language and remember the customer's selection. |

## 7.2 Registration and authentication

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-010 | P0 | Phone registration | A customer shall be able to register using a supported Mongolian mobile number. |
| FR-011 | P0 | OTP request | The app shall request a one-time verification code from the authentication service. |
| FR-012 | P0 | OTP verification | The app shall validate the code through the backend and display a clear success or failure state. |
| FR-013 | P0 | OTP expiry | Expired codes shall be rejected and the customer shall be able to request a new code subject to rate limits. |
| FR-014 | P0 | OTP resend control | The app shall display a resend timer and enforce server-side resend limits. |
| FR-015 | P0 | Existing account handling | If the phone number is already registered, the app shall direct the customer to sign in or recover access rather than create a duplicate account. |
| FR-016 | P0 | Session management | The app shall maintain an authenticated session using secure tokens and backend-controlled expiry. |
| FR-017 | P0 | Sign out | The customer shall be able to sign out; the app shall clear locally held session credentials. |
| FR-018 | P0 | Re-authentication | The system shall require re-authentication for expired sessions and configured sensitive operations. |
| FR-019 | P1 | Biometric sign-in | Customers may enable Face ID / Touch ID / Android biometric authentication after a secure initial sign-in. |
| FR-020 | P1 | Account recovery | Customers shall be guided through the lender-approved account recovery process. |
| FR-021 | P1 | Device/session management | Customers shall be able to view and revoke supported active sessions or trusted devices. |

## 7.3 Customer profile and identity verification

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-022 | P0 | Profile display | Customers shall be able to view the personal information stored on their account. |
| FR-023 | P0 | Profile completeness | The app shall show which required profile fields or verification steps are incomplete. |
| FR-024 | P0 | Identity verification start | Customers shall be able to start the lender-approved identity verification process. |
| FR-025 | P0 | Identity provider handoff | The app shall securely launch or embed the approved identity verification provider flow. |
| FR-026 | P0 | Verification result | The app shall display pending, successful, failed, or action-required results returned by the backend. |
| FR-027 | P0 | Retry guidance | When verification fails, the app shall show a safe, actionable explanation and retry path where allowed. |
| FR-028 | P0 | Profile correction request | Customers shall be able to request correction of eligible profile information. |
| FR-029 | P1 | Document capture | If required by the lender, customers shall be able to capture or upload supported documents. |
| FR-030 | P1 | Document status | The app shall show whether each submitted document is received, under review, accepted, or rejected. |
| FR-031 | P1 | Profile change verification | Changes to sensitive contact or identity information shall require the configured re-verification process. |

## 7.4 Consent and permissions

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-032 | P0 | Consent presentation | The app shall present each required consent in readable language before the related processing begins. |
| FR-033 | P0 | Separate consent records | Each consent shall be recorded separately with type, version, timestamp, customer, and outcome. |
| FR-034 | P0 | Explicit acceptance | The customer shall actively accept required consent; preselected consent boxes shall not be used where explicit consent is required. |
| FR-035 | P0 | Consent history | Customers shall be able to view relevant consent history and current status. |
| FR-036 | P0 | Consent withdrawal | Where withdrawal is supported, the app shall let the customer submit a withdrawal request and explain its effect on services. |
| FR-037 | P1 | Updated consent | When a material consent version changes, the app shall request renewed acceptance where required. |
| FR-038 | P1 | Permission context | Device permissions such as camera and notifications shall be requested in context with an explanation of their purpose. |

## 7.5 Loan products and eligibility

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-039 | P0 | Product listing | Customers shall be able to view loan products available to them or publicly advertised by the lender. |
| FR-040 | P0 | Product details | Each product shall display configurable eligibility, amount range, term range, interest information, fees, and key conditions. |
| FR-041 | P0 | Product availability | The backend shall determine which products are available to each customer. |
| FR-042 | P0 | Eligibility check | A customer shall be able to request an eligibility check where the lender permits it. |
| FR-043 | P0 | Eligibility status | The app shall display eligible, potentially eligible, ineligible, or pending states as defined by the lender. |
| FR-044 | P0 | Pre-qualified amount | If available, the app shall display a pre-qualified amount with a clear explanation that it is indicative and not final approval. |
| FR-045 | P0 | Eligibility explanation | The app shall show an approved customer-facing explanation for unavailable or restricted products without exposing sensitive risk rules. |
| FR-046 | P1 | Product comparison | Customers may compare supported products by amount, term, rate, fees, and other material conditions. |
| FR-047 | P1 | Personalized products | The app may prioritize products based on backend-provided eligibility and relevance. |

## 7.6 Loan calculator and repayment estimate

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-048 | P0 | Amount selection | Customers shall be able to select a loan amount within the product's permitted range and step. |
| FR-049 | P0 | Term selection | Customers shall be able to select a term from the allowed product terms. |
| FR-050 | P0 | Repayment estimate | The app shall request or calculate an indicative repayment estimate using the product's configured method. |
| FR-051 | P0 | Cost breakdown | The estimate shall show principal, interest, applicable fees, estimated installment, and total repayment. |
| FR-052 | P0 | Schedule preview | The customer shall be able to preview the expected payment schedule when supported. |
| FR-053 | P0 | Estimate disclaimer | The app shall distinguish estimated figures from the final approved offer and contractual figures. |
| FR-054 | P0 | Recalculation | Changing amount, term, or permitted repayment option shall refresh the estimate. |
| FR-055 | P1 | Repayment method choice | If multiple repayment methods exist, the customer shall be able to select one and view its impact. |
| FR-056 | P1 | Calculator restore | The app may retain a draft calculator state for a returning customer on the same device. |

**Financial calculation rules**

- The backend shall be the authoritative source for final values.
- Monetary calculations shall use decimal-safe arithmetic; binary floating-point must not be used as the authoritative financial calculation method.
- The calculation method must identify whether the rate is monthly, annual nominal, or effective.
- The system must define day-count convention, rounding, payment dates, holidays, and treatment of partial periods.
- The app shall display a clear estimate timestamp or refresh the estimate when required.
- The estimate must not be represented as an approved loan offer.

## 7.7 Loan application

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-057 | P0 | Start application | An eligible customer shall be able to start an application for a selected product. |
| FR-058 | P0 | Draft creation | The backend shall create a unique application record and return its reference number. |
| FR-059 | P0 | Step indicator | The app shall show the application steps and current progress. |
| FR-060 | P0 | Prefill verified data | The app shall prefill verified profile data where permitted, allowing the customer to review it. |
| FR-061 | P0 | Required fields | The app shall identify mandatory fields and validate them before moving to the next step. |
| FR-062 | P0 | Save progress | The application shall be saved securely so the customer can resume later, subject to backend policy. |
| FR-063 | P0 | Resume application | The customer shall be able to resume an incomplete application. |
| FR-064 | P0 | Duplicate submission protection | Repeated taps, retries, or network replay shall not create duplicate applications. |
| FR-065 | P0 | Application submission | The customer shall review a summary and explicitly submit the application. |
| FR-066 | P0 | Submission receipt | After successful submission, the app shall display the application number and submitted timestamp. |
| FR-067 | P0 | Additional information request | The app shall display requests for missing or additional information and allow the customer to respond. |
| FR-068 | P1 | Application cancellation | The customer may request cancellation while the application is in a cancellable state. |
| FR-069 | P1 | Application history | The customer shall be able to view current and historical applications. |

## 7.8 Income and financial information

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-070 | P0 | Income information step | The app shall collect only the income information required for the selected product and decision process. |
| FR-071 | P0 | Income source | The customer shall be able to select an applicable income source from a configurable list. |
| FR-072 | P0 | Income verification integration | Where available and consented, the app shall initiate the approved income verification process. |
| FR-073 | P0 | Manual income input | If permitted, the customer shall be able to submit income details manually. |
| FR-074 | P1 | Supporting documents | The customer may upload requested payslips, statements, or other supported evidence. |
| FR-075 | P1 | Verification status | The app shall show whether income data is pending, verified, unavailable, or requires further action. |

## 7.9 Credit information and risk assessment workflow

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-076 | P0 | Credit information consent | Required consent shall be captured before requesting credit information. |
| FR-077 | P0 | Credit information request | The backend shall request credit information through the approved provider. |
| FR-078 | P0 | Credit check status | The app shall show a customer-safe pending or completed status. |
| FR-079 | P0 | Risk decision request | The application workflow shall call the lender's authoritative decision service. |
| FR-080 | P0 | Decision result | The app shall handle approved, declined, referred, and additional-information-required results. |
| FR-081 | P0 | Decision explanation | The app shall show an approved customer-facing reason or next step where policy permits. |
| FR-082 | P0 | No client-side approval | The mobile app shall not calculate or independently determine final credit approval. |
| FR-083 | P1 | Reassessment | The backend may initiate reassessment and update the customer-visible status. |

## 7.10 Application tracking and decision

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-084 | P0 | Status display | Customers shall be able to view the latest application status. |
| FR-085 | P0 | Status timeline | The app shall show customer-relevant milestones and their timestamps. |
| FR-086 | P0 | Pending explanation | The app shall explain what is happening while the application is pending. |
| FR-087 | P0 | Approved result | The app shall present the next steps when an application is approved. |
| FR-088 | P0 | Declined result | The app shall show a respectful decline message and any permitted next steps. |
| FR-089 | P0 | Referred result | The app shall explain when further review is required and whether the customer must act. |
| FR-090 | P1 | Status refresh | The app shall refresh status on entry, pull-to-refresh, and relevant push notification events. |

## 7.11 Loan offer and disclosure

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-091 | P0 | Offer display | The customer shall be able to review the final approved amount, term, rate, fees, and repayment details. |
| FR-092 | P0 | Total cost disclosure | The offer shall show the total repayment amount and a breakdown of principal, interest, and fees. |
| FR-093 | P0 | Repayment schedule | The offer shall show the contractual payment dates and amounts before acceptance. |
| FR-094 | P0 | Material terms | The app shall show applicable late-payment, early repayment, extension, and other material terms. |
| FR-095 | P0 | Offer validity | The app shall display the offer expiry date/time if the offer expires. |
| FR-096 | P0 | Offer acceptance | The customer shall explicitly accept the selected offer. |
| FR-097 | P0 | Offer decline | The customer shall be able to decline an offer where the workflow permits. |
| FR-098 | P0 | Offer versioning | The accepted offer shall be linked to an immutable version of the terms shown to the customer. |
| FR-099 | P1 | Revised offer | If the offer changes, the app shall clearly indicate the differences and require a new acceptance. |

## 7.12 Contract and electronic signature

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-100 | P0 | Contract generation | The backend shall generate the contract using the approved offer and contract template. |
| FR-101 | P0 | Contract preview | The customer shall be able to read or download the contract before signing. |
| FR-102 | P0 | Contract acknowledgement | The app shall capture required acknowledgements separately from unrelated marketing consent. |
| FR-103 | P0 | Signature handoff | The app shall initiate the approved electronic signature process. |
| FR-104 | P0 | Signature verification | The backend shall verify completion and return the signed status. |
| FR-105 | P0 | Signature failure | The app shall explain failed or incomplete signing and provide a safe retry path where allowed. |
| FR-106 | P0 | Signed contract access | The borrower shall be able to access the completed contract from the loan details screen. |
| FR-107 | P1 | Contract history | Customers may view prior contract versions or amendments where policy permits. |

## 7.13 Disbursement

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-108 | P0 | Account selection | The customer shall select an eligible disbursement account from verified or approved accounts. |
| FR-109 | P0 | Account confirmation | The app shall display the destination account details for customer confirmation. |
| FR-110 | P0 | Disbursement status | The app shall show pending, processing, successful, or failed disbursement status. |
| FR-111 | P0 | Disbursement result | On success, the app shall show the amount, destination account, timestamp, and reference. |
| FR-112 | P0 | Failure handling | On failure, the app shall show a safe explanation and next step without incorrectly claiming funds were transferred. |
| FR-113 | P0 | Duplicate protection | The backend shall prevent duplicate disbursement caused by repeated requests or client retries. |
| FR-114 | P1 | Disbursement receipt | The customer may download or share an official disbursement receipt. |

## 7.14 Home dashboard

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-115 | P0 | Personalized dashboard | The home screen shall reflect the customer's current state: guest, incomplete verification, no active loan, application pending, active borrower, or past borrower. |
| FR-116 | P0 | Available limit card | If supplied by the backend, the app shall display an indicative available or pre-qualified limit with appropriate qualification. |
| FR-117 | P0 | Active loan summary | Borrowers shall see outstanding balance and the most relevant next payment information. |
| FR-118 | P0 | Next payment card | The app shall show next due amount and due date when applicable. |
| FR-119 | P0 | Quick actions | The dashboard shall provide context-appropriate shortcuts, such as apply, repay, view schedule, or contact support. |
| FR-120 | P0 | Application card | Customers with an active application shall see its current status and next action. |
| FR-121 | P0 | Recent activity | The dashboard shall show recent customer-visible financial activity. |
| FR-122 | P1 | Bento card arrangement | The dashboard may use configurable card modules and responsive two-column Bento Grid layout. |
| FR-123 | P1 | Card prioritization | Important overdue or action-required information shall take precedence over promotional content. |
| FR-124 | P1 | Balance privacy | Customers shall be able to hide or reveal sensitive balance values. |

## 7.15 Active loan management

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-125 | P0 | Loan list | Customers shall be able to view active, closed, and available historical loans. |
| FR-126 | P0 | Loan details | Each loan shall show contract number, principal, outstanding balance, interest, fees, status, and key dates as provided by the backend. |
| FR-127 | P0 | Loan schedule | Customers shall be able to view all installments, amounts, due dates, and payment statuses. |
| FR-128 | P0 | Paid installment state | Paid installments shall be distinguishable from unpaid and overdue installments. |
| FR-129 | P0 | Outstanding balance | The app shall display the current backend-provided balance and its as-of timestamp where appropriate. |
| FR-130 | P0 | Loan document access | Customers shall be able to open or download available loan documents. |
| FR-131 | P1 | Multiple loans | If a customer has multiple loans, the app shall show each separately and provide a consolidated overview where useful. |
| FR-132 | P1 | Loan closure status | When a loan is fully settled, the app shall display a closed status and settlement details. |

## 7.16 Repayment and payment methods

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-133 | P0 | Repayment entry point | The customer shall be able to start repayment from the dashboard, loan details, or schedule. |
| FR-134 | P0 | Amount due display | Before payment, the app shall show the amount due and the payment components where available. |
| FR-135 | P0 | Payment amount | The customer shall be able to pay the due amount using supported methods. |
| FR-136 | P0 | Payment channel selection | The app shall show available payment providers or channels configured by the lender. |
| FR-137 | P0 | Payment confirmation | Before submitting, the app shall show amount, loan reference, destination/merchant, and any applicable fee. |
| FR-138 | P0 | Payment authorization | The app shall complete the payment through the approved provider authorization flow. |
| FR-139 | P0 | Payment status | The app shall handle pending, successful, failed, expired, and reversed payment statuses. |
| FR-140 | P0 | Payment receipt | Successful payments shall produce a receipt with amount, date/time, reference, and loan association. |
| FR-141 | P0 | Payment reconciliation | The app shall not mark a loan installment paid solely because the payment provider returned a client-side success screen; the authoritative backend status must confirm it. |
| FR-142 | P0 | Duplicate payment protection | Payment submission shall use backend idempotency controls and prevent accidental duplicate charges. |
| FR-143 | P0 | Payment retry | The customer shall be able to retry a failed payment only after the current payment status is known or safely resolved. |
| FR-144 | P1 | Partial payment | If supported by product rules, the app shall allow partial payment and clearly explain how it is allocated. |
| FR-145 | P1 | Additional payment | If supported, the customer shall be able to make an additional principal or advance payment and see its effect. |
| FR-146 | P1 | Early settlement quote | If supported, the app shall request an up-to-date full settlement amount from the backend. |
| FR-147 | P1 | Auto repayment | If supported, the customer may configure or revoke an authorized automatic repayment instruction. |
| FR-148 | P1 | Payment method management | Customers may add, remove, or select supported payment methods subject to verification and provider rules. |

## 7.17 Extension, restructuring, and early settlement requests

These features are product-dependent and must be activated only when the lender supports them.

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-149 | P1 | Extension eligibility | The app shall request eligibility from the backend before offering an extension action. |
| FR-150 | P1 | Extension terms | The app shall show revised terms, additional cost, and any schedule impact before submission. |
| FR-151 | P1 | Restructuring request | If supported, the customer shall be able to submit a restructuring request with a reason and required evidence. |
| FR-152 | P1 | Request status | Customers shall be able to track extension or restructuring request status. |
| FR-153 | P1 | Early settlement | The customer shall be able to request or complete early settlement using a current backend quote where supported. |
| FR-154 | P1 | Settlement confirmation | After confirmed settlement, the app shall show the loan closure state and available settlement document. |

## 7.18 Transaction history and statements

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-155 | P0 | Transaction list | Customers shall be able to view loan disbursements, repayments, fees, refunds, and other supported events. |
| FR-156 | P0 | Transaction details | Each transaction shall show type, amount, date/time, status, reference, and related loan. |
| FR-157 | P0 | Transaction filters | Customers shall be able to filter by date range, transaction type, and status where available. |
| FR-158 | P0 | Transaction receipt | Customers shall be able to open and download a receipt for eligible transactions. |
| FR-159 | P1 | Statement generation | Customers may request a statement for a selected period. |
| FR-160 | P1 | Statement export | The app may provide PDF export or another lender-approved format. |
| FR-161 | P1 | Search | Customers may search transaction history by supported fields. |

## 7.19 Notifications and reminders

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-162 | P0 | In-app notification inbox | Customers shall be able to view notifications in the app. |
| FR-163 | P0 | Application notifications | The app shall notify customers about material application status changes. |
| FR-164 | P0 | Payment notifications | The app shall notify customers about successful, failed, pending, or reversed payments as appropriate. |
| FR-165 | P0 | Due reminders | The app shall show configured reminders before payment due dates. |
| FR-166 | P0 | Overdue notices | If a payment becomes overdue, the app shall show the current status and safe next actions. |
| FR-167 | P0 | Read/unread | Customers shall be able to mark notifications as read; unread count shall update. |
| FR-168 | P0 | Deep-linked notification | Selecting a notification shall open the relevant application, loan, transaction, or support destination. |
| FR-169 | P1 | Push permission | The app shall request push notification permission in an appropriate context. |
| FR-170 | P1 | Notification preferences | Customers may manage optional notification categories where policy permits. |
| FR-171 | P1 | Delivery fallback | Important notifications shall use configured fallback channels where required and supported. |

## 7.20 Profile, security, and preferences

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-172 | P0 | Profile information | Customers shall be able to view their saved profile information. |
| FR-173 | P0 | Contact update | Customers shall be able to initiate supported phone or email updates using verification. |
| FR-174 | P0 | Security settings | Customers shall be able to view and manage supported authentication settings. |
| FR-175 | P0 | Privacy settings | Customers shall be able to access relevant privacy information and account data requests. |
| FR-176 | P0 | Consent settings | Customers shall be able to review active consents and submit supported withdrawal requests. |
| FR-177 | P1 | Biometric preference | Customers may enable or disable biometric sign-in on the current device. |
| FR-178 | P1 | App lock | The app may require biometric or device authentication after a configurable inactivity period. |
| FR-179 | P1 | Language preference | Customers may choose from supported application languages. |
| FR-180 | P1 | Theme preference | Customers may select system, light, or dark appearance if supported. |

## 7.21 Help, support, and complaints

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-181 | P0 | FAQ | Customers shall be able to browse frequently asked questions. |
| FR-182 | P0 | Contact information | The app shall show official contact channels and service hours when configured. |
| FR-183 | P0 | Support request | Customers shall be able to submit a support request with category, subject, and description. |
| FR-184 | P0 | Request reference | After submission, the app shall provide a support reference number. |
| FR-185 | P0 | Request status | Customers shall be able to view the status of submitted support requests if the support system exposes it. |
| FR-186 | P0 | Complaint submission | Customers shall be able to submit a complaint through the lender-approved channel. |
| FR-187 | P1 | Attachments | Customers may attach screenshots or relevant documents to a support request, subject to file constraints. |
| FR-188 | P1 | In-app chat | If supported, the app may offer secure chat with support. |
| FR-189 | P1 | Contextual help | The app shall provide relevant help links from application, payment, and loan screens. |

## 7.22 Error, empty, loading, and offline states

| ID | Priority | Requirement | Expected behavior |
|---|---|---|---|
| FR-190 | P0 | Loading state | The app shall show loading feedback for operations that take time. |
| FR-191 | P0 | Empty state | Empty lists shall explain why there is no data and provide a relevant next action. |
| FR-192 | P0 | Error state | Errors shall be presented in clear customer language with a safe recovery action. |
| FR-193 | P0 | Network loss | The app shall detect connection loss and explain which actions cannot be completed. |
| FR-194 | P0 | Retry safety | Retrying a request shall not duplicate a loan application, payment, signature, or disbursement. |
| FR-195 | P0 | Stale data | The app shall identify or refresh data that may be out of date, especially balances and payment statuses. |
| FR-196 | P0 | Session expiry | When a session expires, the app shall request sign-in and preserve only safe, non-sensitive draft state. |
| FR-197 | P1 | Offline cached view | The app may show previously fetched non-sensitive information with a visible last-updated timestamp. |
| FR-198 | P1 | Error reference | The app may display a support reference code for technical failures without exposing internal stack traces. |

---

# 8. Core customer journeys

## 8.1 New customer journey

```text
Open app
   ↓
View onboarding / public products
   ↓
Register phone number
   ↓
Verify OTP
   ↓
Accept required privacy and service terms
   ↓
Complete identity verification
   ↓
View available products
   ↓
Check eligibility
   ↓
Continue to loan application
```

**Success condition:** The customer has a verified account and can access products for which the backend marks them eligible.

## 8.2 Loan application journey

```text
Select loan product
   ↓
Choose amount and term
   ↓
View estimated installment and total cost
   ↓
Start application
   ↓
Confirm personal information
   ↓
Complete income information
   ↓
Grant required credit information consent
   ↓
Complete requested verification / upload documents
   ↓
Submit application
   ↓
Track application status
   ↓
Receive decision
```

**Success condition:** The backend records one application with a unique reference and returns a valid status.

## 8.3 Approved loan and disbursement journey

```text
Application approved
   ↓
Review final offer and full cost
   ↓
Accept offer
   ↓
Review contract
   ↓
Complete electronic signature
   ↓
Select verified disbursement account
   ↓
Confirm disbursement details
   ↓
Backend initiates disbursement
   ↓
Show confirmed result
   ↓
Loan appears in active loans
```

**Success condition:** A valid signed contract exists, the backend confirms the disbursement state, and the loan is visible to the borrower.

## 8.4 Repayment journey

```text
Open active loan
   ↓
View due amount and due date
   ↓
Select Repay
   ↓
Review amount and payment details
   ↓
Choose payment method
   ↓
Authorize payment
   ↓
Payment provider returns result
   ↓
Backend confirms / reconciles payment
   ↓
Show receipt and updated loan status
```

**Success condition:** The payment has an authoritative final status and is correctly associated with the loan.

## 8.5 Overdue journey

```text
Payment becomes overdue
   ↓
Show overdue status and amount information
   ↓
Notify customer through configured channel
   ↓
Show available repayment options
   ↓
Customer initiates payment or contacts support
   ↓
Backend confirms payment or records support request
   ↓
Refresh loan status
```

The app shall not invent penalty amounts or calculate overdue balances independently. These values must come from the authoritative loan system.

---

# 9. Status models

The backend is the source of truth. The following are suggested customer-facing status groups; actual internal statuses may be more detailed.

## 9.1 Application statuses

| Internal / API state (example) | Customer-facing label | Available customer action |
|---|---|---|
| `draft` | Ноорог | Continue / cancel if allowed |
| `information_required` | Нэмэлт мэдээлэл шаардлагатай | Submit requested information |
| `submitted` | Илгээсэн | View details |
| `verification_pending` | Баталгаажуулж байна | Wait / provide requested action |
| `under_review` | Шалгаж байна | View status |
| `approved` | Батлагдсан | Review offer |
| `rejected` | Татгалзсан | View permitted explanation |
| `offer_expired` | Саналын хугацаа дууссан | Restart if allowed |
| `cancelled` | Цуцлагдсан | View history |
| `disbursing` | Олголт хийгдэж байна | View status |
| `disbursed` | Олгогдсон | Open active loan |
| `failed` | Алдаа гарсан | Follow safe recovery action |

## 9.2 Loan statuses

| State (example) | Customer-facing label |
|---|---|
| `active` | Идэвхтэй |
| `due_soon` | Төлөх хугацаа ойртсон |
| `partially_paid` | Хэсэгчлэн төлсөн |
| `overdue` | Хугацаа хэтэрсэн |
| `settlement_pending` | Хаалт хүлээгдэж байна |
| `closed` | Хаагдсан |
| `restructured` | Нөхцөл өөрчлөгдсөн |
| `written_off` | Дотоод тусгай төлөв — зөвхөн баталсан customer-facing wording ашиглана |

## 9.3 Payment statuses

| State (example) | Customer-facing label | Notes |
|---|---|---|
| `created` | Үүсгэсэн | Payment intent created |
| `pending` | Хүлээгдэж байна | Awaiting provider/backend result |
| `processing` | Боловсруулж байна | Do not show as paid |
| `succeeded` | Амжилттай | Must be backend-confirmed |
| `failed` | Амжилтгүй | Retry only when safe |
| `expired` | Хугацаа дууссан | Payment intent expired |
| `reversed` | Буцаагдсан | Show reversal details |
| `refunded` | Буцаан олгосон | Show refund reference |

---

# 10. Business rules

| ID | Rule |
|---|---|
| BR-001 | All product limits, rates, terms, fees, and eligibility rules must be controlled by the backend. |
| BR-002 | A displayed pre-qualified amount is not a final loan approval or guaranteed disbursement. |
| BR-003 | A customer must complete the required verification and consent steps before the related credit process can proceed. |
| BR-004 | The customer must see the final loan terms and total repayment before accepting the offer. |
| BR-005 | The customer must explicitly accept the offer and complete required contract signing before disbursement. |
| BR-006 | The mobile app must never independently approve a loan or modify the authoritative loan balance. |
| BR-007 | All payment and disbursement operations must be protected against duplicate submission. |
| BR-008 | A client-side success response is not sufficient to mark a loan payment or disbursement as complete. |
| BR-009 | Repayment allocation order must be provided by the loan system and disclosed where relevant. |
| BR-010 | Partial payment, early repayment, full settlement, extension, and restructuring are available only if enabled for the product and customer. |
| BR-011 | Expired offers must not be accepted unless the backend explicitly renews them. |
| BR-012 | The app must display the timestamp of material financial data when freshness could affect a customer decision. |
| BR-013 | Customer-facing reason messages must come from approved wording; sensitive scoring rules must not be exposed. |
| BR-014 | Marketing communication preferences must be separate from service-critical notifications and required consents. |
| BR-015 | All important customer actions and state transitions must be auditable. |

---

# 11. External systems and integration requirements

The app communicates with the lender's backend, which orchestrates external providers. The mobile client should not directly hold provider secrets or make privileged calls.

| Integration | Purpose | Trigger / data |
|---|---|---|
| Authentication service | OTP, session, refresh, sign-out | Phone number, OTP, session token |
| Customer / CRM service | Customer profile and contact data | Customer ID, profile fields |
| KYC / identity provider | Identity verification | Identity reference, result, status |
| Consent service | Consent records and versions | Consent type, version, decision, timestamp |
| Credit bureau / credit information provider | Credit information check | Consent reference, customer reference, result status |
| Income / salary data provider | Verify income where supported | Consent reference, customer reference, verified data/status |
| Risk / scoring service | Loan decision | Application reference, decision, reason codes |
| Loan origination system (LOS) | Application workflow | Application, documents, status |
| Loan management system (LMS) | Contract, balance, schedule, loan status | Loan ID, schedule, balance, status |
| E-signature provider | Contract signing | Contract document, signer reference, signature result |
| Bank / payment provider | Disbursement and repayment | Payment intent, account, amount, provider reference |
| Notification service | Push, SMS, email | Event type, customer channel, template |
| Document service | Secure contracts, statements, receipts | Document ID, access permission |
| Support / ticketing system | Customer inquiries and complaints | Ticket data, reference, status |
| Analytics / event pipeline | Product analytics and funnel tracking | Pseudonymous event, timestamp, app version |

### Integration rules

- APIs must use TLS and authenticated service-to-service communication.
- The mobile app must not contain provider credentials, signing secrets, or privileged API keys.
- Each financial operation must have a unique backend operation reference.
- Payment and disbursement requests must support idempotency.
- Provider callbacks/webhooks must be verified by the backend.
- The backend must reconcile provider outcomes with internal loan and transaction records.
- Timeouts and provider outages must result in a pending or recoverable state, not a false success.
- Personally identifiable information must not be sent to analytics unless explicitly approved and protected.
- API contracts must define error codes, retry rules, timeouts, and status polling behavior.

---

# 12. Core data entities

The following is a conceptual entity list, not a finalized database schema.

| Entity | Purpose | Key attributes |
|---|---|---|
| Customer | Customer identity and account | `customer_id`, status, phone, created_at |
| CustomerProfile | Personal profile | name, registration reference, contact data |
| Verification | Identity/KYC workflow | provider, reference, status, verified_at |
| Consent | Consent record | type, version, outcome, timestamp |
| LoanProduct | Product configuration | product_id, name, amount range, term rules |
| Eligibility | Customer product eligibility | customer_id, product_id, status, indicative limit |
| LoanApplication | Loan request | application_id, product_id, amount, term, status |
| ApplicationDocument | Evidence submitted | document_id, type, status, secure reference |
| CreditAssessment | Credit/risk workflow result | assessment_id, status, decision reference |
| LoanOffer | Final approved offer | amount, rate, term, fees, expiry, version |
| LoanContract | Contract record | contract_id, version, signature status |
| BankAccount | Eligible account | account_id, masked number, bank, verification status |
| Loan | Active or historical loan | loan_id, principal, balance, status |
| RepaymentSchedule | Installments | installment_id, due_date, due_amount, status |
| Payment | Customer payment | payment_id, amount, channel, status, provider reference |
| Transaction | Financial event | transaction_id, type, amount, timestamp, status |
| Notification | Customer message | notification_id, type, read status, created_at |
| SupportTicket | Support request | ticket_id, category, status, created_at |
| AuditEvent | Traceable action | actor, action, resource, timestamp, correlation_id |

---

# 13. API capability map

Exact URLs and payloads will be defined in API specifications. The following is a capability-level checklist.

| Capability | Example operation |
|---|---|
| App configuration | Get supported app configuration |
| Registration | Start registration |
| OTP | Request / verify / resend OTP |
| Authentication | Sign in / refresh / sign out |
| Profile | Get / update customer profile |
| Verification | Start verification / get verification status |
| Consent | Get required consents / submit consent / get history |
| Products | List products / get product details |
| Eligibility | Check eligibility / get available products |
| Calculator | Get repayment estimate |
| Applications | Create / update draft / submit / get details / list |
| Documents | Upload / list / get status |
| Credit check | Initiate / get status |
| Loan decision | Get application decision |
| Offer | Get offer / accept / decline |
| Contract | Generate / get / sign / get signature status |
| Accounts | List eligible accounts / verify account |
| Disbursement | Initiate / get status |
| Loans | List / get details / get schedule |
| Repayments | Get amount due / create payment intent / get payment status |
| Settlement | Get settlement quote / submit settlement |
| Transactions | List / filter / get details |
| Statements | Request / download statement |
| Notifications | List / read / update preferences |
| Support | Create ticket / list / get ticket |
| Audit | Record relevant client telemetry via approved endpoint |

---

# 14. UX and design-system requirements

These requirements describe how functional capabilities should be exposed in the interface.

## 14.1 Navigation and layout

- Use a five-destination primary navigation: Home, Loans, Transactions, Notifications, Profile.
- Use Bento Grid as a dashboard composition pattern, not as a replacement for information architecture.
- Use one dominant card for the most important customer state.
- Give each card one clear purpose and a clear action.
- Keep loan amounts, next payment, due date, and overdue information visually prominent.
- Adapt the dashboard to customer state rather than showing identical cards to every user.

## 14.2 Financial information

- Display amounts in MNT with consistent grouping and currency labels.
- Use tabular digits for balances and repayment values.
- Visually distinguish indicative values from confirmed contractual values.
- Display fee and interest breakdowns before offer acceptance and payment confirmation.
- Do not hide important fees or material conditions behind unnecessary interactions.
- Show last-updated information for time-sensitive balances and payment status.

## 14.3 Liquid Glass usage

Use Liquid Glass selectively for navigation bars, toolbars, floating controls, and transient overlays where supported by the OS. Use stable solid surfaces for loan summaries, balances, forms, schedules, and other information-heavy components.

## 14.4 Required component states

Every interactive component shall define applicable states:

- Default
- Pressed
- Focused
- Disabled
- Loading
- Success
- Warning
- Error
- Empty
- Offline / unavailable

## 14.5 Accessibility

- Support Dynamic Type and system text scaling.
- Provide meaningful VoiceOver / TalkBack labels.
- Do not communicate status by color alone.
- Meet accessible contrast requirements.
- Provide sufficiently large touch targets.
- Support Reduce Motion.
- Ensure forms can be completed using assistive technologies.

---

# 15. Non-functional requirements (supporting requirements)

Although this document focuses on functional scope, these supporting requirements are essential for a financial application.

| ID | Area | Requirement |
|---|---|---|
| NFR-001 | Security | All network communication must use TLS. |
| NFR-002 | Security | Authentication tokens and sensitive local values must be stored using platform-secure storage. |
| NFR-003 | Security | Sensitive actions must use backend authorization and configured step-up authentication. |
| NFR-004 | Security | The application must not log OTPs, passwords, full identity numbers, full account numbers, or payment secrets. |
| NFR-005 | Privacy | Collect only data required for the stated purpose and approved product process. |
| NFR-006 | Privacy | Sensitive fields must be masked in appropriate screens and notifications. |
| NFR-007 | Reliability | The app must recover safely from network interruption and process restart. |
| NFR-008 | Reliability | Financial operations must be idempotent and reconcilable. |
| NFR-009 | Performance | Common read-only screens should load within the product's agreed performance budget under normal network conditions. |
| NFR-010 | Observability | App and backend operations must carry correlation references for support and investigation. |
| NFR-011 | Compatibility | Support the minimum OS versions defined in the release policy. |
| NFR-012 | Localization | Use localized date, number, and currency formatting consistently. |
| NFR-013 | Accessibility | Support platform accessibility features and testing. |
| NFR-014 | Resilience | Third-party outages must not create incorrect financial success states. |
| NFR-015 | Audit | Material customer actions and financial state transitions must be auditable. |

---

# 16. Analytics and product events

Analytics must use pseudonymous identifiers and must not contain unnecessary personal or financial data.

Suggested events:

| Event | Trigger |
|---|---|
| `app_opened` | App enters foreground |
| `onboarding_completed` | User completes onboarding |
| `registration_started` | Phone registration starts |
| `registration_completed` | Account registration succeeds |
| `otp_verification_failed` | OTP verification fails |
| `kyc_started` | Identity verification starts |
| `kyc_completed` | Identity verification completes |
| `product_viewed` | Product details opened |
| `eligibility_check_started` | Eligibility check requested |
| `eligibility_check_completed` | Eligibility result received |
| `calculator_used` | Loan estimate requested |
| `application_started` | Application draft created |
| `application_submitted` | Application submitted |
| `application_status_viewed` | Application status opened |
| `offer_viewed` | Final offer opened |
| `offer_accepted` | Offer accepted |
| `contract_signed` | Signature confirmed |
| `disbursement_completed` | Disbursement confirmed |
| `repayment_started` | Repayment flow started |
| `repayment_completed` | Payment confirmed |
| `support_request_created` | Support request submitted |

Analytics events must not be treated as the financial system of record.

---

# 17. Acceptance criteria for release-critical flows

## AC-01 — Registration

- Given a new customer with a valid supported phone number,
- When they request and correctly enter a valid OTP,
- Then the backend creates or activates the customer account and the app enters the authenticated state.
- An expired or invalid OTP must not authenticate the customer.
- Repeated registration attempts must not create duplicate customer accounts.

## AC-02 — Identity verification

- Given an authenticated customer who has not completed required KYC,
- When they start the configured identity verification flow,
- Then the provider process opens and the backend records the verification reference.
- When a result is returned, the app displays the authoritative status.
- A client-side callback alone must not mark verification as successful.

## AC-03 — Loan estimate

- Given a loan product with valid server-configured amount and term rules,
- When the customer changes the amount or term,
- Then the app retrieves or calculates an estimate using the configured repayment method.
- The app displays principal, interest, fees, installment estimate, and total repayment where applicable.
- The estimate is clearly identified as non-binding.

## AC-04 — Application submission

- Given an eligible customer with all mandatory application data,
- When the customer reviews and submits the application,
- Then one application is created with a unique reference.
- Repeated taps or retry requests must not create duplicate applications.
- The app displays the submitted status and reference number.

## AC-05 — Final offer acceptance

- Given an approved application with a valid offer,
- When the customer opens the offer,
- Then all material terms and total cost are visible before acceptance.
- The customer can accept or decline.
- Acceptance is linked to the exact offer version shown.
- An expired offer cannot be accepted without backend renewal.

## AC-06 — Contract signing

- Given an accepted offer and a generated contract,
- When the customer completes the approved signing flow,
- Then the backend verifies the signature and marks the contract as signed.
- The app provides access to the signed contract.
- An incomplete or failed signing attempt must not trigger disbursement.

## AC-07 — Disbursement

- Given a signed contract and eligible destination account,
- When the backend initiates disbursement,
- Then the app displays the returned processing state.
- Only a backend-confirmed successful disbursement may be shown as completed.
- Retried requests must not result in duplicate disbursements.

## AC-08 — Repayment

- Given an active loan with an amount due,
- When the customer selects a payment method and confirms payment,
- Then a payment intent is created with a unique reference.
- The app displays pending until the authoritative result is received.
- A successful payment is reflected in the loan schedule only after backend confirmation.
- Duplicate submission must not cause duplicate charging.

## AC-09 — Loan dashboard

- Given a borrower with an active loan,
- When the customer opens Home,
- Then the app displays current outstanding balance, next payment, due date, and relevant quick actions when the backend provides them.
- Financial values must show an accurate status and freshness indicator where required.

## AC-10 — Error recovery

- Given a payment or application request that times out,
- When the customer returns to the relevant screen,
- Then the app checks the existing operation status before offering a retry.
- The app must not assume failure or success solely from the timeout.
- The customer must receive an understandable next step.

---

# 18. Release prioritization

## MVP — Required for first production release

1. App launch and onboarding
2. Phone registration and OTP
3. Authentication and session management
4. Customer profile
5. Required identity verification
6. Consent capture and history
7. Loan product listing and details
8. Eligibility check
9. Loan calculator and estimate
10. Loan application and draft persistence
11. Income and required document submission
12. Credit information / risk workflow orchestration
13. Application tracking
14. Final offer and cost disclosure
15. Contract review and signing
16. Disbursement
17. Home dashboard
18. Active loan details and schedule
19. Repayment and payment status
20. Transaction history and receipts
21. Essential notifications
22. Profile and security
23. FAQ, contact, support request
24. Loading, error, empty, offline, and recovery states
25. Audit, idempotency, and monitoring support

## Release 1.1 / 1.2

- Additional repayment and early settlement
- Statement export
- Device/session management
- Improved notification preferences
- Product comparison
- Personalized dashboard cards
- Multiple active loan support enhancements
- In-app support chat, if operationally ready

## Later releases

- Extension and restructuring requests
- Auto repayment instructions
- Advanced financial insights
- Budgeting and financial wellness
- Additional payment products
- Wallet or broader financial ecosystem capabilities

These later features must be activated only when the lender's operational, legal, risk, and integration capabilities support them.

---

# 19. Open questions for product and operations

The following decisions must be confirmed before detailed UX, API contracts, and implementation estimates are finalized.

| ID | Question | Why it matters |
|---|---|---|
| Q-01 | Which exact loan products are available in the first release? | Determines product catalogue and application forms |
| Q-02 | What are the minimum and maximum loan amounts and terms per product? | Determines calculator and validation |
| Q-03 | Which interest calculation and repayment methods are used? | Determines estimate, schedule, and disclosures |
| Q-04 | Which fees, commissions, penalties, and taxes may apply? | Determines total cost breakdown |
| Q-05 | Which KYC and identity sources are available? | Determines verification journey |
| Q-06 | Which credit bureau and consent process are used? | Determines credit check flow |
| Q-07 | Which income verification and bank statement sources are available? | Determines income step |
| Q-08 | Is a co-borrower or guarantor supported? | Adds additional identity, consent, and document flows |
| Q-09 | Which electronic signature method is accepted? | Determines contract journey |
| Q-10 | Which banks and payment providers support disbursement and repayment? | Determines account and payment options |
| Q-11 | Are partial payment, early repayment, extension, and restructuring supported? | Determines loan management features |
| Q-12 | Which customer-facing decline reasons can be disclosed? | Determines decision UX and compliance |
| Q-13 | What are the service hours and support channels? | Determines support and SLA messaging |
| Q-14 | Which minimum iOS and Android versions must be supported? | Determines implementation choices |
| Q-15 | Which systems are authoritative for application, contract, balance, and payment status? | Prevents conflicting customer information |

---

# 20. Definition of Done

A feature is complete only when all applicable conditions are met:

- The happy path and failure paths are implemented.
- Backend authorization and server-side validation are enforced.
- Loading, empty, disabled, pending, success, and error states are designed.
- Sensitive actions require the configured confirmation and authentication.
- Financial operations are idempotent and have traceable references.
- Customer-facing status reflects the backend source of truth.
- Analytics events are implemented without unnecessary personal data.
- Accessibility and localization are tested.
- API timeout, retry, duplicate submission, and app-restart scenarios are tested.
- Unit, integration, and end-to-end tests pass.
- Product, Risk, Operations, Security, and Compliance approve the applicable workflow.

---

## Appendix A — Suggested feature/module structure

```text
SENDUP/
├── App/
│   ├── Launch
│   ├── Onboarding
│   ├── Navigation
│   └── RemoteConfig
├── Authentication/
│   ├── Registration
│   ├── OTP
│   ├── SignIn
│   ├── Biometrics
│   └── Session
├── Customer/
│   ├── Profile
│   ├── KYC
│   ├── Documents
│   └── Consent
├── Home/
│   ├── Dashboard
│   ├── BentoCards
│   └── QuickActions
├── Lending/
│   ├── Products
│   ├── Eligibility
│   ├── Calculator
│   ├── Application
│   ├── AssessmentStatus
│   ├── Offer
│   ├── Contract
│   └── Disbursement
├── Loans/
│   ├── LoanList
│   ├── LoanDetails
│   ├── RepaymentSchedule
│   ├── EarlySettlement
│   └── LoanRequests
├── Payments/
│   ├── PaymentMethods
│   ├── Repayment
│   ├── PaymentStatus
│   ├── Transactions
│   └── Receipts
├── Notifications/
├── Support/
│   ├── FAQ
│   ├── Contact
│   └── Tickets
├── Settings/
│   ├── Security
│   ├── Privacy
│   ├── Language
│   └── Appearance
└── Shared/
    ├── DesignSystem
    ├── Networking
    ├── Analytics
    ├── Localization
    └── ErrorHandling
```

## Appendix B — Requirement traceability

Recommended traceability chain:

```text
Business objective
    ↓
Functional requirement (FR-ID)
    ↓
User story
    ↓
UX screen / interaction
    ↓
API capability
    ↓
Backend service / business rule
    ↓
Test case / acceptance criterion
    ↓
Release milestone
```

Every P0 requirement should map to at least one design artifact, API contract, implementation task, and test case.
