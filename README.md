# City Scroll

Set your radius. Explore. A free app that shows short videos from local food and event businesses inside the distance you're willing to travel.

## Files

| File | What it is |
| --- | --- |
| `index.html` | The whole app. One file, no build step. |
| `supabase_setup.sql` | Creates the database tables, access rules and video storage. Run it once in Supabase. |
| `supabase_safety.sql` | Adds reporting, blocking and delete-account. Run it once, right after `supabase_setup.sql`. |
| `manifest.webmanifest`, `apple-touch-icon.png`, `icon-192.png`, `icon-512.png` | The home-screen icon and app settings, so City Scroll opens full screen like an app when added to a phone. |

## Two modes

- **Sample mode:** if the two Supabase values near the top of `index.html` are left as placeholders, the app runs with fictional sample businesses and stores everything on the device. Good for demos.
- **Live mode:** once the Project URL and publishable key are pasted in, the app uses Supabase for real accounts, shared videos, likes, saves and comments.

## Setup in short

1. Create a Supabase project and run `supabase_setup.sql`, then `supabase_safety.sql`, in the SQL Editor.
2. In Supabase, turn off "Confirm email" for the pilot (Authentication, Sign In / Providers, Email).
3. Paste the Project URL and the publishable key into `index.html` where it says `YOUR_SUPABASE_URL` and `YOUR_SUPABASE_KEY`.
4. Import this repository into Vercel with the framework preset "Other" and deploy.

The publishable key is meant to be public. Never put the Supabase secret key in this repository.

## Not built yet

Payments, password reset, and terms and privacy pages. Reports from users are in Supabase under Table Editor > reports.
