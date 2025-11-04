# HydroScan Setup Guide

## Fix "Database error saving new user"

Follow these steps to set up your Supabase database:

### Step 1: Install Dependencies

```bash
npm install
```

### Step 2: Set Up Supabase Project

1. Go to [https://supabase.com](https://supabase.com)
2. Create a new project (or use existing one)
3. Wait for the project to finish setting up

### Step 3: Configure Environment Variables

1. Copy `.env.example` to `.env`:
   ```bash
   cp .env.example .env
   ```

2. Get your Supabase credentials:
   - Go to your Supabase project dashboard
   - Click on **Settings** (gear icon) → **API**
   - Copy the following:
     - **Project URL** → `VITE_SUPABASE_URL`
     - **anon public** key → `VITE_SUPABASE_ANON_KEY`

3. Update your `.env` file:
   ```env
   VITE_SUPABASE_URL=https://your-project-id.supabase.co
   VITE_SUPABASE_ANON_KEY=your_anon_key_here
   ```

### Step 4: Set Up Database Schema

Run the migrations in order from the `supabase/migrations/` folder:

1. Go to your Supabase project dashboard
2. Click on **SQL Editor** in the left sidebar
3. Run each migration file in order:

**Migration 01: Initial Schema**
- Click **New Query**
- Copy contents of `supabase/migrations/01_initial_schema.sql`
- Paste and click **Run**
- Creates all 14 tables (users, devices, sensors, alerts, etc.)

**Migration 02: RLS Policies**
- Click **New Query**
- Copy contents of `supabase/migrations/02_rls_policies.sql`
- Paste and click **Run**
- Sets up Row Level Security for multi-tenant isolation

**Migration 03: Functions & Triggers**
- Click **New Query**
- Copy contents of `supabase/migrations/03_functions_triggers.sql`
- Paste and click **Run**
- Creates automatic triggers and helper functions

**Migration 04: Seed Data**
- Click **New Query**
- Copy contents of `supabase/migrations/04_seed_data.sql`
- Paste and click **Run**
- Adds alert templates and firmware versions

See `supabase/migrations/README.md` for detailed documentation.

### Step 5: Enable Email Authentication

1. In Supabase dashboard, go to **Authentication** → **Providers**
2. Make sure **Email** is enabled
3. Configure email settings (optional):
   - You can use Supabase's built-in email service
   - Or configure your own SMTP settings

### Step 6: Start the Application

```bash
npm run dev
```

Visit `http://localhost:5173` and try signing up again!

## Troubleshooting

### Error: "Invalid API key"
- Double-check your `.env` file has the correct `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`
- Make sure to restart the dev server after changing `.env`

### Error: "relation does not exist"
- Make sure you ran the `database-setup.sql` script in Supabase SQL Editor
- Check that all tables were created successfully

### Error: "Email not confirmed"
- Check your email for confirmation link
- Or disable email confirmation in Supabase: **Authentication** → **Settings** → Disable "Enable email confirmations"

## Optional: Disable Email Confirmation (for development)

1. Go to **Authentication** → **Settings**
2. Scroll to **Email Auth**
3. Uncheck **Enable email confirmations**
4. Click **Save**

Now you can sign up without email verification!
