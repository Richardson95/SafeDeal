# SafeDeal: Launch & Licensing Plan

_Record of the licensing and launch discussion, 14 December 2026._
_All prices are approximate as of late 2026, at about ₦1,550 to $1. Confirm every fee before paying, and have a Nigerian fintech lawyer review the plan._

---

## 1. Final decisions

| Topic | Decision |
|---|---|
| Market | **Nigeria only** |
| Currency | **Naira only.** No USD, GBP or EUR, so no foreign-exchange licensing |
| Users | **Social and informal vendors** (Instagram, Facebook, TikTok, WhatsApp, Jiji, offline) and **individual buyers**. Not limited to registered companies |
| App stores | **Google Play and Apple App Store** at launch. The App Store is a must |
| Who holds the money | **Not SafeDeal.** Paystack balance (with Paystack's written approval) or a partner bank's escrow account |
| Payment methods | **Bank transfer is the main method.** Card is optional (the buyer pays the card fee). **USSD removed** |
| Fee | **Flat by deal size, ₦500 to ₦6,000** (section 7), ₦5,000 minimum deal. **Split 50/50 by default**; parties can change it per deal. Per deal only, no subscription |
| Identity checks | **Buyers:** nothing beyond sign-up, up to **₦100k per deal**; BVN plus selfie above that. Refunds go back to the account they paid from. **Vendors:** must verify with **BVN plus a selfie** to sell; they're paid only into a bank account in their BVN name |
| Licence and setup budget | **₦1.5M** |

---

## 2. What SafeDeal does (why licensing matters)

- A buyer pays into escrow. The money is held until the buyer confirms delivery, then paid out to the vendor, or refunded after a dispute.
- Identity checks in tiers, disputes with evidence, deal chat, notifications.
- **Holding a customer's money until a condition is met is regulated by the CBN, even if it's only for 24 hours.** This one fact drives the whole licensing plan.

---

## 3. Licences and registrations needed

| # | What | What it's for | Cost | How to get it |
|---|---|---|---|---|
| 1 | **CAC company registration (Ltd)** | Legal entity. Required by Apple, Google, Paystack and banks | ~₦70,000 through an agent (~₦25k yourself) | Online at the CAC portal: reserve the name, file incorporation. 1–3 weeks |
| 2 | **TIN and VAT (NRS, formerly FIRS)** | Tax. Charge 7.5% VAT on your fees | Free | TIN comes with CAC; register for VAT on the NRS portal |
| 3 | **SCUML (EFCC)** | Anti-money-laundering registration that banks and partners ask for | Free | Online at scuml.org with your CAC documents |
| 4 | **NDPC registration** (Nigeria Data Protection Act) | You process NIN, BVN, selfies and financial data | ₦10k a year at launch → ₦100k (~1,000+ users) → ₦250k (~5,000+ users) | NDPC portal. Appoint a Data Protection Officer (you can do this yourself at first) |
| 5 | **NDPC yearly compliance audit** | Required yearly filing | ~₦200k | Through a licensed Data Protection Compliance Organisation (DPCO) |
| 6 | **D-U-N-S number** | Required for organisation accounts on both stores | Free | Dun & Bradstreet (Apple has a lookup tool). Up to ~2 weeks |
| 7 | **Google Play Developer (organisation)** | Publishing on Android | $25 one time (~₦40k) | play.google.com/console. Complete the Financial Features declaration |
| 8 | **Apple Developer Program (organisation)** | Publishing on iOS | $99 a year (~₦155k) | developer.apple.com. Must be the company providing the service |
| 9 | **Trademark "SafeDeal"** | Protects the brand | ~₦70k | Nigerian Trademarks Registry (online) |
| 10 | **Written approval from the party holding the money** | Paystack's (or the partner bank's) OK for escrow-style use | Free | See section 5. **Apple will ask for proof** |

**Consumer protection (FCCPC):** applies because customers are the public. You need fair terms and a clear complaints channel. There's no licence fee.

### Not needed now (only needed if you change course)
| Situation | What you would need |
|---|---|
| SafeDeal holds the money in its own account | CBN **Mobile Money Operator** licence: **₦2bn** share capital, 6–18 months. (A PSSP licence at ₦100m **cannot** hold customer funds) |
| Foreign currencies | Separate CBN permission |
| UK | FCA EMI licence (about €350k capital) |
| EU | EMI licence (€350k capital, usable across the EU) |
| US | FinCEN MSB registration, plus a money transmitter licence in each state ($1m+ in total) |

---

## 4. ₦1.5M budget

| Item | Cost |
|---|---|
| CAC Ltd registration (agent) | ₦70,000 |
| TIN/VAT, SCUML, D-U-N-S | ₦0 |
| NDPC registration | ₦10,000 |
| NDPC yearly compliance audit | ₦200,000 |
| Trademark "SafeDeal" | ₦70,000 |
| Google Play ($25, one time) | ₦40,000 |
| Apple Developer ($99 a year) | ₦155,000 |
| Lawyer: Terms, Privacy Policy, AML policy, partner agreement | ₦350,000 |
| Domain, website, business email | ₦40,000 |
| ID-check credits (NIN or BVN plus selfie) | ₦150,000 |
| SMS OTP credits | ₦30,000 |
| Hosting (6 months) | ₦60,000 |
| iOS builds with Codemagic (free tier) | ₦0 |
| Paystack / partner bank | ₦0 upfront, paid per transaction |
| **Cash buffer for refunds and fees (keep this aside)** | ₦300,000 |
| **Total** | **≈ ₦1,475,000** |
| **Left over** | **≈ ₦25,000** |

Pay the NDPC tier upgrades from revenue as the user count grows.

### Order of steps
1. CAC registration → TIN → open a corporate bank account → SCUML
2. Talk to Paystack (and a partner bank as a backup) and get **written approval** of the escrow flow
3. NDPC registration → lawyer drafts the Terms, Privacy Policy and AML policy
4. Google Play and Apple developer accounts (D-U-N-S first)
5. Closed testing → public launch in Nigeria

---

## 5. How the money flows (why Paystack alone isn't enough)

- **Paystack is a payment gateway, not a custodian.** By default it settles to your bank account, usually the next business day. If the money lands in SafeDeal's normal company account, **SafeDeal is holding customer money**, which needs the ₦2bn licence.
- **The 24-hour holding period doesn't change the law.** Holding funds until the buyer confirms is still holding customer funds. Some deals will also take longer: buyers forget to confirm, deliveries run late, disputes happen.

### Option A: Paystack only (practical for launch)
1. The buyer pays through Paystack (bank transfer).
2. The money **stays in the Paystack balance**. Don't settle it to the company bank account.
3. When the buyer confirms, pay the vendor through **Paystack Transfers**.
4. Move **only SafeDeal's fee** to the company bank account.
5. **Tell Paystack exactly what you're doing at sign-up and get their approval in writing.** Without it they can freeze the balance, with customers' money in it.

### Option B: partner bank escrow (the most solid setup)
- Paystack collects the money and **settles it into an escrow or trust account at a partner bank** (a commercial bank's corporate escrow account, or a provider such as Providus, Wema or Anchor).
- SafeDeal instructs releases and refunds; the bank holds the money.

### Rules needed either way
- **Automatic release** after the inspection window if the buyer stays silent
- **Late-delivery refund:** every deal has an agreed delivery date. If it passes, the buyer can report it in the app; 48 hours after the delivery date, if still not delivered, an **admin presses Refund** and the money goes back to the account the buyer paid from (not automatic)
- **Funds frozen** while a dispute is open
- Pay vendors only into bank accounts **in their verified name** (must match their BVN)
- Refund buyers **to the account they paid from**, never to a new one

---

## 6. Gateways and services

| Service | What it does | Options | Rough price |
|---|---|---|---|
| Payment gateway | Collects buyer payments (bank transfer, optional card) | Paystack (main), Flutterwave or Monnify as backup | Transfer about 1% capped at ₦300; card 1.5% + ₦100, capped at ₦2,000 |
| Escrow custody (Option B) | Holds funds | Bank corporate escrow account, Providus, Wema, Anchor | Per transaction or monthly |
| Payouts | Pays vendors, makes refunds, checks account names | Paystack Transfers | ₦10 / ₦25 / ₦50 per transfer |
| ID checks | NIN, BVN, selfie liveness (CAC optional for a "Verified business" badge) | Dojah, Prembly, Smile ID, Youverify | ~₦50–₦300 per check |
| AML/sanctions screening | PEP and sanctions checks, suspicious-transaction flags | Youverify, ComplyAdvantage, Sumsub | Custom pricing |
| SMS OTP | Sign-up and security codes | Termii, Africa's Talking | ~₦4–₦8 per SMS (NCC-registered sender ID) |
| Email | OTP, password reset, receipts | Amazon SES, Resend | Free to ~$20 a month |
| Push notifications | Deal alerts | Firebase Cloud Messaging and APNs | Free |
| Hosting and database | Backend, ledger | AWS, GCP, Supabase | ~₦60k for 6 months at the start |
| File storage | Dispute evidence, ID documents (encrypted) | S3, Google Cloud Storage | Low |
| Staff login | Dispute-agent console | Google Workspace | ~$6–$8 per user a month |

---

## 7. Fees and margins (flat fee by deal size, split 50/50; bands changed 17 Dec)

Minimum deal ₦5,000. Split 50/50 by default; the creator can set buyer-pays-all or vendor-pays-all, and the other side agrees by accepting.

"Paystack costs" assumes the worst case: 1.5% + ₦100 (capped at ₦2,000) to collect, plus ₦10/₦25/₦50 to pay the vendor out. If bank transfer turns out to be billed as a dedicated virtual account (1% capped at ₦300), costs are lower and margins higher. Confirm with Paystack.

| Deal amount | SafeDeal fee | Each side pays (50/50) | Paystack costs at band top | SafeDeal keeps at band top (before 7.5% VAT) |
|---|---|---|---|---|
| ₦5,000 – ₦10,000 | ₦500 | ₦250 | ~₦275 | ~₦225 |
| ₦10,001 – ₦20,000 | ₦750 | ₦375 | ~₦425 | ~₦325 |
| ₦20,001 – ₦35,000 | ₦1,000 | ₦500 | ~₦650 | ~₦350 |
| ₦35,001 – ₦50,000 | ₦1,500 | ₦750 | ~₦875 | ~₦625 |
| ₦50,001 – ₦100,000 | ₦2,500 | ₦1,250 | ~₦1,650 | ~₦850 |
| ₦100,001 – ₦250,000 | ₦3,000 | ₦1,500 | ~₦2,050 | ~₦950 |
| ₦250,001 – ₦500,000 | ₦4,000 | ₦2,000 | ~₦2,050 | ~₦1,950 |
| ₦500,001 – ₦1,000,000 | ₦5,000 | ₦2,500 | ~₦2,050 | ~₦2,950 |
| above ₦1,000,000 | ₦6,000 | ₦3,000 | ~₦2,050 | ~₦3,950 |

**No subscriptions** (dropped 16 Dec): per-deal fees only for launch. Paystack's per-deal cost made heavy subscribers loss-making, and Apple may demand in-app purchase. Revisit later with a deal cap.

- Card is optional, and the **buyer pays the card fee** on top.
- Paystack keeps its fee when a payment is refunded, which is why the cash buffer exists.

---

## 8. App Store and Google Play requirements

**Both stores**
- **Organisation account** under the CAC company, with a D-U-N-S number
- **Privacy Policy URL** and Terms, drafted by a lawyer
- **In-app account deletion** (required by both stores). Built 16 Dec: Settings → Delete account, blocked while deals are open. **Google Play also needs a web page** where people can request deletion without the app; put one on the website
- **Proof of who holds the money** (Paystack or partner approval letter). Apple often asks for this for finance apps
- A **demo login** for reviewers
- Store availability set to **Nigeria only**

**Apple only**
- iOS builds need a Mac. Use **Codemagic** (free tier) or rent a cloud Mac (~$25–$30 a month)
- An iPhone for testing, or a friend's through TestFlight
- **No Apple in-app purchase is needed.** Escrow for real-world goods and services may use Paystack and bank transfer
- Expect 1–3 review rounds

**Content risk:** done 16 Dec. The whole "Digital product" category (accounts, courses, software, domains) is removed from the app. Reviewers and payment partners would likely flag account sales, and digital goods are hard to settle in a dispute.

---

## 9. Market validation survey

- **Tool:** Google Forms, with responses linked to Google Sheets
- **Title:** "Tired of Online Scams? Quick 1-Minute Survey"
- **Description:** "We hold your money safely until you receive your item. 1-minute survey."
- **Settings:** don't collect emails; "Limit to 1 response" off; "Submit another response" link off; confirmation message "Thank you! SafeDeal is coming soon."

### Questions
1. Are you mainly a… (Buyer / Vendor/seller / Both)
2. Where do you buy or sell online? _(several allowed)_
3. Buyers: has a vendor ever collected your money and then blocked you or not delivered?
3b. Vendors: has a buyer ever taken your item without paying (fake transfer alert, refused to pay on delivery, disappeared)?
4. Have you ever refused to buy because you didn't trust the vendor?
5. Vendors: have you lost sales because buyers didn't trust you?
6. How do you pay or get paid now? _(several allowed)_
7. Would you use an app where the buyer pays into a safe account first, the vendor ships knowing the money is secured, and the vendor gets paid once the buyer receives the item?
8. What would you pay for that safety, on a ₦20,000 item?
9. Who should pay the fee?
10. What size are most of your online purchases or sales?
11. Would you verify your identity (NIN or BVN plus a selfie) to use it?
12. What would make you trust this app? _(several allowed)_
13. Want early access? Drop your WhatsApp number or email _(optional)_

> **To do:** the live form still has the old Q3, no Q3b, the old Q7 wording, and is missing Q12 ("What would make you trust this app?"). Fix these before sharing further.

### WhatsApp share message
> 🛑 *Ever paid a vendor and got blocked?* Or sent an item and the buyer never paid? 😤
>
> I'm building *SafeDeal*, an app that holds the money safely until the buyer receives the item, so neither side gets scammed.
>
> Please help with a *1-minute survey* (just tick boxes) 🙏
> 👉 [LINK]
>
> Kindly forward to your buyer and vendor groups too. Thank you! 💙

### Early results (7 responses, 14 Dec 2026)
| Finding | Result | Decision it led to |
|---|---|---|
| Refused to buy over distrust | **7/7** (5 "many times") | Confirms the core problem |
| Lost money to a scam | 4/7 | |
| Would use the app | 7/7 "Yes, definitely" | Treat with caution (see below) |
| Payment method used | **Bank transfer 7/7**; no card or USSD users | Bank transfer main, card optional, USSD removed |
| Typical deal size | **₦10k–₦50k** (5/7) | ₦300 minimum fee (now ₦500, 16 Dec) |
| Fee on a ₦20k item | ₦300–₦500 or "any reasonable fee"; nobody said "nothing" | About 2% with a ₦300 minimum (replaced by flat fees, 16 Dec) |
| Who pays the fee | **Split 50/50** (5/7) | 50/50 is the default |
| Willing to verify ID | Yes 2, "only for big amounts" 3, No 2 | Buyers: no checks up to ₦100k. Vendors: BVN plus selfie (changed 16 Dec) |

**Caveats:** 7 responses, probably from people you know, with only one pure vendor. Target **100+ strangers**, especially vendors in Jiji, Instagram and market WhatsApp groups. Then test real intent with a waitlist or pilot drawn from the people who left contacts.
