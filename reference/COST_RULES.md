# COST rules that matter for queries

Source: the four PDFs in `resources/`, read on 9 Dec 2026. Summaries only (no copied text); the PDFs prevail.
- **A** = COST 088/21 Rules and Principles for COST activities, v2.0 (1 Nov 2026).
- **B** = COST 089/21 Rules for COST Actions, v2.0 (1 Nov 2026).
- **C** = COST 094/21 Annotated Rules for COST Actions, v4.0 (in force 1 Nov 2026).
- **Glossary** = Annex II of A, v2.0 (1 Nov 2026).
- Plain text: `pdftotext -layout -f <page> -l <page> resources/<file>.pdf -` (poppler installed 9 Dec). Tick/cross tables are graphics, so read them as images: the `Read` tool with `pages` (PDF page = printed page in B; printed page + 1 in C). The matrices below were read that way from B (pages 9, 12, 13).

**Rules change on 1 November of most years** (C history: v2.0 2024, v3.0 2025, v4.0 2026). Amounts, caps and eligibility are time-dependent: for a past window, say which rule version the numbers assume. This file describes the 2026 version unless noted.

## 1. Hierarchy and activity types
- Level A (principles) prevails over B (Action rules), which prevails over C (annotated handbook, adopted by the Executive Board). Together: "COST Implementation Rules". (A art. 2)
- COST activities (A art. 1): COST Actions, COST Innovators Grants (CIG), other centrally managed activities (COST Connect, COST Academy, external communication, cross-cutting), pilot projects. This is why KPI queries exclude CIG Actions (`cost_action.domain_id = 13`) unless asked.
- Networking activities an Action can fund (B 6.1): Meetings (MC, Core Group, WG, workshops, conferences, other), Training Schools, Mobility (STSM, Virtual Mobility), presentations at third-party conferences (ITC, YRI, Dissemination), plus other expenses (dissemination and communication products, OERSA, Virtual Networking Support). (C annexes 1-4)
- MC1 (first MC meeting) is organised and funded centrally by COST, not through the Grant Holder. (B 7.1)

## 2. Actions: lifecycle and money
- Start = date of MC1, 4 to 9 months after CSO approval. Duration 4 years. Extension: 6 months, no extra budget, requested in the last year; a force majeure extension is decided by the Executive Board. (B art. 2)
- The CSO can terminate an Action (scientific reasons or breach). (B art. 2)
- Funding runs through the COST Grant System: a Grant Holder (a legal entity in a Full or Cooperating Member, EC/EU body or European RTD Organisation) signs the Action Grant Agreement (AGA); budget per Grant Period; Work and Budget Plan (WBP) approved per Grant Period. (B art. 7)
- The first Grant Period budget is identical for all new Actions; later budgets depend on the number of Full/Cooperating Member countries and NNCs among WG members, and past performance. (C 7.2.1)
- FSAC (Financial and Scientific Administration and Coordination) = Grant Holder's contribution, at most 15% of actual eligible expenses of annexes 1-4. (C annex 5)
- Unspent budget is returned or retained at the end of each Grant Period. Undue amounts are recovered by deduction from the next instalment or at the first instalment of the next period. (B 7.2, C 7.6)

## 3. People and positions
- **MC Member**: nominated by the CNC of a Full or Cooperating Member, up to 2 per country. **MC Observer**: nominated by the CNC of a Partner Member (up to 2) or by a Specific Organisation (max 1). (B 3.1)
- Before MC1 nomination is direct; after MC1 it needs tacit MC validation (MC may refuse within 4 weeks with a written scientific justification). (B 3.1)
- Substitution is by proxy, maximum 6 months, from WG members of the same Member or Specific Organisation. (B 3.2)
- Voting: one vote per Full or Cooperating Member; Partner Members and Specific Organisations do not vote; quorum 2/3 of Full/Cooperating Members; the Chair does not vote. (B 3.8, C 3.8.3)
- MC Members and Observers must take part in at least one WG, and a WG application by an MC member cannot be rejected. (B 3.4, C 4.1.1.2)
- **The elected Chair represents the Action, no longer their country**; the CNC may nominate another MC member for that country. This affects MC-by-country counts. (C 3.9.1)
- **Mandatory leadership positions**: Chair, Vice Chair and GH Scientific Representative (elected at MC1), WG Leaders, Grant Awarding Coordinator, Science Communication Coordinator. Other positions (e.g. WG co-leaders) are free. Positions are listed on the e-COST leadership page. (B 3.9)
- Chair and Vice Chair must be MC Members or Observers at election and must not share the same legal entity or Member. The GH SR must be an MC member/observer affiliated with the Grant Holder. (B 3.9, C 3.9.2)
- Inclusiveness targets: at least one mandatory position reserved for an ITC-affiliated person; at least one leadership position (mandatory or other) reserved for a YRI, judged at the time of election. (B 3.9, C 3.9.2)
- **Who may hold which position (B 3.9 table; tick = allowed)**, by affiliation of the person:
  - Chair, Vice Chair, GH SR, Grant Awarding Coordinator: legal entity in a Full/Cooperating Member, EC/EU body, European RTD Organisation. Not allowed: Partner Member, International Organisation, NNC, IPC.
  - WG Leader, Science Communication Coordinator: also allowed for Partner Member and International Organisation; not for NNC and IPC.
  - Other leadership positions (WG co-leader, international advisor...): allowed for all affiliations.
- A change of country affiliation by a position holder must be reported to the MC, which may keep the person in post. (B 3.9)
- Core Group: elected by the MC; at least Chair, Vice Chair and WG leaders. (B 3.6)
- Incompatibilities: active CSO delegates, CNCs, Scientific Committee members and COST staff cannot be MC or WG members, ad-hoc contributors or rapporteurs; reviewers of a proposal cannot be MC/WG members of the resulting Action. (B 4.2)

## 4. Participation and affiliation
- WG member: any individual with an affiliation to a legal entity anywhere in the world. **New in v4.0 (1 Nov 2026): at most 8 concurrent Actions as WG member** (C 4.1.1.1). The Glossary defines "concurrent" as an approved WG role in an Action covered by an active grant period.
- Ad-hoc contribution: by MC invitation only. Participation never gives an automatic right to reimbursement. (B 4.1)
- **Affiliation** = any recognised relationship with a legal entity (work contract, research study programme enrolment, NGO voluntary service, emeritus status). (C 4.1.1.1.1)
- **Country of affiliation = the seat of the legal entity**; for entities with several seats the country of the workplace. No personal address for the affiliation. (C 4.1.1.1.1)
- **The affiliation address, not the personal country, decides the category** (user, 10 Dec): access to leadership positions (section 3 table) and eligibility for reimbursement (section 5 table) both use the country and category of the affiliation. Example: a person whose personal country is Suriname but who is affiliated with a Belgian university counts as Belgian (a Full Member entity).
- In queries this means: use the affiliation country (organisation address of the primary affiliation) for any eligibility or position-access logic; `user.address_country_code` is not the basis. Users without a primary affiliation have no category (JOIN_GUIDE section 2).
- **Users with several affiliations must mark one as primary in their e-COST profile.** This is the rule behind `user.primary_professional_affiliation_id`.
- Probe 21 (10 Dec, JOIN_GUIDE section 2): the 47% without a primary affiliation are mostly profiles outside any Action, but 17.8% of people with an active MC delegate or WG member nomination (23,060 of 129,205) also have none, although participants must be affiliated and mark one as primary.
- Country categories: Full, Cooperating, Partner Members; Near Neighbour Countries (NNC); International Partner Countries (IPC, third states); Specific Organisations (EC/EU bodies, European RTD organisations, International Organisations). ITC and NNC lists are in the external Country and Organisations Table; in the data use `country_affiliation`. (A annex I, Glossary)
- International Organisations join an Action only after a mutual-benefit check by COST; this is presumed for EC/EU bodies and European RTD organisations. (B art. 1)

## 5. Eligibility and reimbursement of events (meetings and training schools)
- Reimbursement is not limited to events: STSMs, conference grants and the other grants (section 6) are also reimbursed or paid, but they are **not events** (user, 10 Dec). The travel rules below (invitation, attendance list, daily allowance, OTRR) are for events; grants follow the grant-awarding process of section 6.
- Reimbursement is the MC's decision per event; MC meetings may reimburse all eligible members or one per Full/Cooperating Member. (B 6.2)
- **Eligibility to receive financial support (B 6.4 table)**, by affiliation. Columns: invited individual / local organiser at meetings; trainer / trainee / local organiser at Training Schools; ITC or YRI conference grant; all other networking activities.
  - Full/Cooperating Member entity, NNC entity: eligible in every column.
  - Partner Member entity: paid at the Partner Member's cost (dedicated budget line), not from the Action grant.
  - EC/EU body: at its own cost (no cascade funding).
  - European RTD Organisation: eligible everywhere except the ITC/YRI conference grant.
  - International Organisation and IPC entity: invited individual at meetings only once in the lifetime of the Action; trainer at Training Schools; nothing else.
  - Footnotes: ITC Conference Grants only for individuals affiliated in an ITC or NNC; YRI Conference Grants only for YRIs.
- **Where activities may take place (B 6.3 table)**: virtual and Full/Cooperating Member locations for meetings and for Training Schools and other activities; Partner Member and IPC locations for Training Schools and other activities only (no meetings); NNC for both; Specific Organisations follow the rule of the territory where they are vested.
- Claim conditions (C A1-3.1): accept the e-COST invitation within 2 weeks; sign the attendance list each day; submit the Online Travel Reimbursement Request (OTRR) within 15 calendar days after the event ends; upload receipts; no double funding.
- **Daily allowance** (lump sum for accommodation, meals, short-distance travel up to 100 km one way, incidentals): 100% outbound travel day, 100% each attended day, 40% for the return travel day, 50% when the whole trip is a single day without overnight stay. Only one outbound and one inbound day count. (C A1-3.1.3.1)
- The daily allowance rate depends on the event country; the MC may reduce it equally for all (Training Schools: one rate for trainers, one for trainees). (C A1-3.1.3.1)
- The daily allowance calculation was changed on 1 Nov 2024 and 1 Nov 2025 (C history): old claims may follow other formulas.
- **Long-distance travel** = 101 km or more one way, between main transport hubs; reimbursed at face value up to **EUR 1,500**. A stopover of more than 24 hours makes the unrelated leg ineligible (30% of the ticket deducted if the legs cannot be split); a layover is up to 24 hours. (C A1-3.1.3.2)
- A participant on an STSM who attends a meeting can claim the long-distance travel and 50% of the daily allowance. Co-located events never exceed 100% per day. (C A1-3.1)
- **Local Organiser Support (LOS)** is a maximum grant by unique invited participants who signed in, and event duration (C A1-3.2.2).
  - Face-to-face or hybrid, 1 / 2 / 3+ days: up to 25 participants EUR 1,000 / 2,000 / 3,500; 26-50: 2,000 / 4,000 / 6,000; 51-100: 4,000 / 6,000 / 8,500; 101-200: 6,000 / 8,500 / 10,000.
  - Online, 1 / 2 / 3+ days: up to 25: 350 / 700 / 900; 26-50: 900 / 1,500 / 3,000; 51-100: 2,500 / 3,500 / 4,500; 101-200: 3,500 / 5,500 / 7,000.
  - Co-located meetings count as one event (one LOS); a Training School next to them is a separate LOS. LOS is paid after the event to an institutional account.

## 6. Grants awarded by Actions (annex 2) and other lines
- Maximum amounts (C A2-3; decided by the MC or Core Group): **STSM up to EUR 4,000**; **Virtual Mobility up to EUR 1,500**; **ITC, YRI and Dissemination Conference grants up to EUR 2,500 face-to-face or EUR 500 online**; **Virtual Networking Support (VNS) up to EUR 4,000 per Grant Period, at most one per period** (C A4-2.3).
- No overlapping grants for the same person in the same Grant Period (VNS excepted); no two different conference grant types in the same period. (C A2-3)
- Activity dates must lie inside one active Grant Period (no overlap of two periods). An STSM host institution must be in a different country than the applicant's country of affiliation. (C A2-2.3)
- Grantee reports within 30 days after the activity ends or 15 days after the Grant Period ends, whichever is first; STSM grantees may get up to 50% pre-payment. (C A2-2.3)
- Conference grants: ITC Conference (ITC or NNC affiliated), YRI Conference (YRIs, introduced 1 Nov 2024), Dissemination Conference (an Action participant presenting the Action's work). The 2024 date matches the sub-type dates in JOIN_GUIDE.
- OERSA (other expenses related to scientific activities): bank statements, consumables, equipment rental, shipping; virtual collaboration tools at most EUR 500 per Grant Period. VAT and bank fees of the Grant Holder are not eligible. (C annex 4)
- Grants are not subject to VAT deduction and are not employment costs. (C A2-3)

## 7. Breaches and sanctions (probably the content of v2 `user_sanction`; the link is not verified)
- Sanctionable breaches (A art. 6, C III): COST Principles, Excellence and Inclusiveness Policy, Conflict of Interests rules, rules for participants, financial fraud, reporting obligations, MC duties.
- Measures (A art. 6): exclusion from one or from all or some COST activities for a set duration; termination of WG membership; exclusion from a procedure or the expert database; revocation of a leadership position (after consulting the CNC); budget reduction; termination of an Action. The first measure in the A list is truncated in the extraction.
- Who decides: the MC or core group for the lighter measures (activity exclusion, WG termination); COST Administration for the others except termination of an Action; the CSO for termination. The COST Director revokes a Chair or MC member/observer; the Head of Science revokes other leaders. (A art. 6, C III.2)
- Only wilful, gross or recurrent breaches lead to sanctions; a warning can replace a sanction and is kept on file for recurrence. Financial fraud is always gross. Exclusion after mismanagement has a duration fixed by the Executive Board. (A art. 6, C III.2.8)
- Notice periods to answer a notification: 15 calendar days for individuals, 30 for a Grant Holder in the cases read. (C III.1-III.2)
- Failure to declare a conflict of interests or breach of confidentiality in a review always leads to exclusion from the expert database. (C III.2.10)

## 8. Definitions confirmed by the Glossary (v2.0)
- **YRI**: under 40; remains YRI during the calendar year of turning 40. This is `year - birth_year <= 40` (CONTEXT rule 32). The v2.0 text is a clarification of the earlier definition.
- **Action Participant**: MC member, MC observer, WG member or ad-hoc contributor.
- **Grant Holder** roles: Manager, Scientific Representative, Financial Representative, Legal Representative.
- **ITC Conference Grant**: for an Action Participant affiliated in an ITC or NNC.
- Networking activities that can receive financial support: Meeting, Training School, STSM, Virtual Mobility, Dissemination Conference, ITC Conference Grant, YRI Conference Grant; Virtual Networking Support is a separate support activity.
- **Close relative** (conflict of interests): first-degree relative or a dependent.
- **Open Call** accepts proposals continuously; the **Collection Date** is when proposals gathered in a period are sent for evaluation.
