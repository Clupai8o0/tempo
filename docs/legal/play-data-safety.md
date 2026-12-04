# Play Console answers for Android 1.0 (R1) - draft

**Answer:** the app collects one thing, the email (and feature picks) of people who join the AI waitlist. Everything else stays on the phone, which Google does not count as collected.

Re-check this page when sign-in, sync or Pro ship (R2): those add account data.

## Data safety form
| Question | Answer | Why |
|---|---|---|
| Does the app collect or share user data? | Yes, collects | The waitlist sends an email to our API |
| Shared with third parties? | No | Vercel and Neon process it for us, which Google counts as service providers, not sharing |
| Encrypted in transit? | Yes | HTTPS only |
| Can people ask for deletion? | Yes | Email the contact address in the privacy policy (no account exists in 1.0) |
| Personal info: Email address | Collected, optional, purpose: Developer communications | We email once when a picked feature opens |
| App activity: Other actions (which AI features were picked) | Collected, optional, purpose: Developer communications | Stored with the email. A judgement call; declaring it is the safe side |
| Health and fitness, workouts, PINs, profiles | Not collected | Never leave the phone. Google: data processed only on the device is not disclosed |

## Check before submitting
| Item | Why it needs a look |
|---|---|
| Hashed IP for spam limits, kept up to a day | Not held in memory only, so not "ephemeral". Play's list of data types does not name IP addresses; read the Data safety help and declare under "Fraud prevention, security, and compliance" if a type fits |
| Android's own backup to the person's Google account (`allowBackup=true`) | Our help search did not say whether Google treats this as our collection. Check the Data safety help |

## Other Play forms
| Form | Suggested answer |
|---|---|
| Health apps declaration | Activity and fitness tracking. Not a medical device, no medical claims |
| Target audience | 18 and over (the policy allows 13+ to use it; targeting under 18 adds review rules) |
| Content rating (IARC questionnaire) | No violence, sex, gambling, user chat or location sharing. Expect the lowest rating |
| Ads | No ads |
| Privacy policy URL | `https://tempo.clupai.com/privacy` (live once the placeholders in `apps/web/lib/legal.ts` are filled) |
